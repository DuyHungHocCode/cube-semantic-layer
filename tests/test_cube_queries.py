import base64
import hashlib
import hmac
import json
import os
import time
import urllib.parse
import urllib.request
from decimal import Decimal
from pathlib import Path
from urllib.error import HTTPError

import psycopg2
import pytest
import yaml
from dotenv import load_dotenv

ROOT = Path(__file__).resolve().parents[1]
load_dotenv(ROOT / ".env")

pytestmark = pytest.mark.skipif(
    os.getenv("RUN_CUBE_INTEGRATION") != "1",
    reason="Set RUN_CUBE_INTEGRATION=1 after PostgreSQL, product, and Cube are ready.",
)

API_URL = os.getenv("CUBE_API_URL", "http://localhost:4000/cubejs-api/v1")
API_SECRET = os.getenv("CUBEJS_API_SECRET", "change_me_in_production_use_random_string")
DATABASE_URL = os.getenv(
    "DATABASE_URL", "postgresql://synthea:synthea_pass@localhost:5432/synthea"
)


def _b64url(value: bytes) -> str:
    return base64.urlsafe_b64encode(value).rstrip(b"=").decode("ascii")


def _jwt() -> str:
    header = _b64url(json.dumps({"alg": "HS256", "typ": "JWT"}).encode())
    payload = _b64url(
        json.dumps(
            {
                "iat": int(time.time()),
                "exp": int(time.time()) + 3600,
                "securityContext": {},
            }
        ).encode()
    )
    signature = hmac.new(
        API_SECRET.encode(), f"{header}.{payload}".encode(), hashlib.sha256
    ).digest()
    return f"{header}.{payload}.{_b64url(signature)}"


def _cube_get(endpoint: str, query: dict | None = None) -> dict:
    params = ""
    if query is not None:
        params = "?" + urllib.parse.urlencode({"query": json.dumps(query)})
    retries = int(os.getenv("CUBE_CONTINUE_WAIT_RETRIES", "30"))
    sleep_seconds = float(os.getenv("CUBE_CONTINUE_WAIT_SLEEP_SECONDS", "2"))

    for attempt in range(retries + 1):
        request = urllib.request.Request(
            f"{API_URL}/{endpoint}{params}",
            headers={"Authorization": _jwt()},
        )
        try:
            with urllib.request.urlopen(request, timeout=90) as response:
                payload = json.load(response)
        except HTTPError as error:
            response_body = error.read().decode("utf-8", errors="replace")
            raise AssertionError(
                f"Cube API HTTP {error.code} for {endpoint} query={query}: {response_body}"
            ) from error
        if payload.get("error") == "Continue wait" and attempt < retries:
            time.sleep(sleep_seconds)
            continue
        if "error" in payload:
            raise AssertionError(
                f"Cube API returned an error for {endpoint} query={query}: "
                f"{payload.get('error') or payload}"
            )
        return payload

    raise AssertionError(f"Cube API returned no payload for {endpoint} query={query}")


def _cube_measure(member: str) -> Decimal | None:
    payload = _cube_get("load", {"measures": [member]})
    assert "data" in payload, f"Cube response has no data for {member}: {payload}"
    value = payload["data"][0].get(member)
    return Decimal(str(value)) if value is not None else None


def _expected_totals() -> dict[str, Decimal | None]:
    sql_path = ROOT / "tests" / "semantic" / "phase1_reconciliation.sql"
    with (
        psycopg2.connect(DATABASE_URL) as connection,
        connection.cursor() as cursor,
    ):
        cursor.execute(sql_path.read_text(encoding="utf-8"))
        return {member: value for member, value in cursor.fetchall()}


def _meta_cubes() -> dict[str, dict]:
    payload = _cube_get("meta")
    return {cube["name"]: cube for cube in payload["cubes"]}


def _member_names(cube: dict) -> set[str]:
    names: set[str] = set()
    for member_type in ("measures", "dimensions", "segments"):
        names.update(member["name"].split(".")[-1] for member in cube.get(member_type, []))
    return names


def test_public_view_contract() -> None:
    contract = yaml.safe_load(
        (ROOT / "tests" / "semantic" / "expected_members.yml").read_text(
            encoding="utf-8"
        )
    )
    cubes = _meta_cubes()

    for view_name, expected in contract["public_views"].items():
        assert view_name in cubes, f"Missing public view: {view_name}"
        members = _member_names(cubes[view_name])
        required = set(expected.get("required_measures", [])) | set(
            expected.get("required_dimensions", [])
        )
        assert required <= members, f"{view_name} missing members: {required - members}"
        assert len(members) == expected["member_count"], (
            f"{view_name} expected {expected['member_count']} members, got {len(members)}"
        )
        member_hash = hashlib.sha256("\n".join(sorted(members)).encode()).hexdigest()
        assert member_hash == expected["member_contract_sha256"], (
            f"{view_name} public member contract changed"
        )

    public_members = set().union(
        *(_member_names(cubes[name]) for name in contract["public_views"])
    )
    assert not (set(contract["forbidden_public_members"]) & public_members)


def test_total_measures_reconcile() -> None:
    for member, expected in _expected_totals().items():
        actual = _cube_measure(member)
        if expected is None:
            assert actual is None, f"{member}: expected NULL, got {actual}"
            continue
        assert actual is not None, f"{member}: expected {expected}, got NULL"
        tolerance = max(Decimal("0.000001"), abs(expected) * Decimal("0.000001"))
        assert abs(actual - expected) <= tolerance, (
            f"{member}: expected {expected}, got {actual}, tolerance {tolerance}"
        )


@pytest.mark.parametrize(
    ("measure", "dimension"),
    [
        ("EncounterAnalytics.encounterCount", "EncounterAnalytics.organizationName"),
        ("EncounterAnalytics.encounterCount", "EncounterAnalytics.patientGender"),
        ("EncounterAnalytics.encounterCount", "EncounterAnalytics.providerName"),
        ("EncounterAnalytics.encounterCount", "EncounterAnalytics.payerName"),
        ("EncounterAnalytics.encounterCount", "EncounterAnalytics.encounterTypeName"),
        ("DiseaseAnalytics.diagnosisEventCount", "DiseaseAnalytics.diagnosisName"),
        ("DiseaseAnalytics.diagnosisEventCount", "DiseaseAnalytics.patientGender"),
        ("DiseaseAnalytics.diagnosisEventCount", "DiseaseAnalytics.organizationName"),
        ("DiseaseAnalytics.diagnosisEventCount", "DiseaseAnalytics.providerName"),
        ("MedicationAnalytics.medicationEventCount", "MedicationAnalytics.medicationName"),
        ("MedicationAnalytics.medicationEventCount", "MedicationAnalytics.payerName"),
        ("MedicationAnalytics.medicationEventCount", "MedicationAnalytics.reasonDiagnosisName"),
        ("MedicationAnalytics.medicationEventCount", "MedicationAnalytics.providerName"),
        ("ObservationAnalytics.observationCount", "ObservationAnalytics.observationName"),
        ("ObservationAnalytics.observationCount", "ObservationAnalytics.patientGender"),
        ("ObservationAnalytics.observationCount", "ObservationAnalytics.organizationName"),
        ("ObservationAnalytics.observationCount", "ObservationAnalytics.providerName"),
        ("ProcedureAnalytics.procedureEventCount", "ProcedureAnalytics.procedureName"),
        ("ProcedureAnalytics.procedureEventCount", "ProcedureAnalytics.reasonDiagnosisName"),
        ("ProcedureAnalytics.procedureEventCount", "ProcedureAnalytics.organizationName"),
        ("ProcedureAnalytics.procedureEventCount", "ProcedureAnalytics.providerName"),
    ],
)
def test_many_to_one_breakdown_preserves_total(measure: str, dimension: str) -> None:
    total = _cube_measure(measure)
    payload = _cube_get("load", {"measures": [measure], "dimensions": [dimension]})
    grouped_total = sum(
        (Decimal(str(row[measure])) for row in payload["data"] if row.get(measure) is not None),
        Decimal(0),
    )
    assert total == grouped_total


@pytest.mark.parametrize(
    ("measure", "time_dimension"),
    [
        ("EncounterAnalytics.encounterCount", "EncounterAnalytics.encounterStartAt"),
        ("DiseaseAnalytics.diagnosisEventCount", "DiseaseAnalytics.conditionStartDate"),
        ("MedicationAnalytics.medicationEventCount", "MedicationAnalytics.medicationStartAt"),
        ("ObservationAnalytics.observationCount", "ObservationAnalytics.measuredAt"),
        ("ProcedureAnalytics.procedureEventCount", "ProcedureAnalytics.procedureStartAt"),
    ],
)
def test_month_grouping_returns_data(measure: str, time_dimension: str) -> None:
    total = _cube_measure(measure)
    payload = _cube_get(
        "load",
        {
            "measures": [measure],
            "timeDimensions": [
                {
                    "dimension": time_dimension,
                    "granularity": "month",
                }
            ],
        },
    )
    assert payload["data"]
    grouped_total = sum(
        (Decimal(str(row[measure])) for row in payload["data"] if row.get(measure) is not None),
        Decimal(0),
    )
    assert grouped_total == total


@pytest.mark.parametrize(
    ("ratio", "numerator", "denominator"),
    [
        (
            "PatientPopulation.deceasedRate",
            "PatientPopulation.deceasedPatientCount",
            "PatientPopulation.patientCount",
        ),
        (
            "EncounterCostAnalytics.encounterCoverageRate",
            "EncounterCostAnalytics.totalEncounterPayerCoverage",
            "EncounterCostAnalytics.totalEncounterClaimCost",
        ),
    ],
)
def test_ratio_reconciles_components(ratio: str, numerator: str, denominator: str) -> None:
    payload = _cube_get("load", {"measures": [ratio, numerator, denominator]})
    row = payload["data"][0]
    numerator_value = Decimal(str(row[numerator]))
    denominator_value = Decimal(str(row[denominator]))
    ratio_value = Decimal(str(row[ratio])) if row[ratio] is not None else None

    if denominator_value == 0:
        assert ratio_value is None
    else:
        expected = numerator_value / denominator_value
        assert ratio_value is not None
        assert abs(ratio_value - expected) <= Decimal("0.000001")


def test_distinct_patients_are_non_additive_across_months() -> None:
    measure = "EncounterAnalytics.uniqueEncounterPatients"
    total = _cube_measure(measure)
    payload = _cube_get(
        "load",
        {
            "measures": [measure],
            "timeDimensions": [
                {
                    "dimension": "EncounterAnalytics.encounterStartAt",
                    "granularity": "month",
                }
            ],
        },
    )
    monthly_sum = sum(
        (Decimal(str(row[measure])) for row in payload["data"] if row.get(measure) is not None),
        Decimal(0),
    )
    assert total is not None
    assert monthly_sum >= total


def test_observation_numeric_query_requires_explicit_code_and_unit() -> None:
    sql = """
        SELECT d.ma_quan_sat, f.ma_don_vi, f.ma_kieu_gia_tri, AVG(f.gia_tri_so)
        FROM product.fact_quan_sat f
        JOIN product.dim_quan_sat d ON d.quan_sat_sk = f.quan_sat_sk
        WHERE f.gia_tri_so IS NOT NULL
          AND f.ma_don_vi IS NOT NULL
          AND f.ma_kieu_gia_tri IS NOT NULL
        GROUP BY d.ma_quan_sat, f.ma_don_vi, f.ma_kieu_gia_tri
        ORDER BY COUNT(*) DESC
        LIMIT 1
    """
    with (
        psycopg2.connect(DATABASE_URL) as connection,
        connection.cursor() as cursor,
    ):
        cursor.execute(sql)
        expected_row = cursor.fetchone()
    if expected_row is None:
        pytest.skip("No numeric observations available")

    observation_code, unit, value_type, expected_average = expected_row
    payload = _cube_get(
        "load",
        {
            "measures": ["ObservationAnalytics.averageNumericValue"],
            "dimensions": [
                "ObservationAnalytics.observationCode",
                "ObservationAnalytics.unit",
                "ObservationAnalytics.valueType",
            ],
            "filters": [
                {
                    "member": "ObservationAnalytics.observationCode",
                    "operator": "equals",
                    "values": [observation_code],
                },
                {
                    "member": "ObservationAnalytics.unit",
                    "operator": "equals",
                    "values": [unit],
                },
                {
                    "member": "ObservationAnalytics.valueType",
                    "operator": "equals",
                    "values": [value_type],
                },
            ],
        },
    )
    assert len(payload["data"]) == 1
    actual = Decimal(str(payload["data"][0]["ObservationAnalytics.averageNumericValue"]))
    expected = Decimal(str(expected_average))
    tolerance = max(Decimal("0.000001"), abs(expected) * Decimal("0.000001"))
    assert abs(actual - expected) <= tolerance
