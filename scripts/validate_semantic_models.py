import hashlib
import json
import re
from pathlib import Path

import yaml

ROOT = Path(__file__).resolve().parents[1]
MODEL_DIR = ROOT / "cube" / "model"
EXPECTED_CUBES = 18
EXPECTED_VIEWS = 8
RELATIONSHIPS = {"one_to_one", "one_to_many", "many_to_one"}


def load_documents(folder: Path) -> list[tuple[Path, dict]]:
    documents = []
    for path in sorted(folder.rglob("*.yml")):
        data = yaml.safe_load(path.read_text(encoding="utf-8"))
        if not isinstance(data, dict):
            raise TypeError(f"{path}: YAML root must be a mapping")
        documents.append((path, data))
    return documents


def find_null_paths(value: object, path: str = "root") -> list[str]:
    if value is None:
        return [path]
    if isinstance(value, dict):
        return [
            null_path
            for key, child in value.items()
            for null_path in find_null_paths(child, f"{path}.{key}")
        ]
    if isinstance(value, list):
        return [
            null_path
            for index, child in enumerate(value)
            for null_path in find_null_paths(child, f"{path}[{index}]")
        ]
    return []


def to_snake_case(value: str) -> str:
    value = re.sub(r"(.)([A-Z][a-z]+)", r"\1_\2", value)
    return re.sub(r"([a-z0-9])([A-Z])", r"\1_\2", value).lower()


def validate() -> None:
    documents = load_documents(MODEL_DIR)
    cubes: dict[str, tuple[Path, dict]] = {}
    views: dict[str, tuple[Path, dict]] = {}

    for path, document in documents:
        null_paths = find_null_paths(document)
        assert not null_paths, f"{path}: Cube v1.7 YAML cannot transpile null values: {null_paths}"
        for cube in document.get("cubes", []):
            name = cube["name"]
            assert name not in cubes and name not in views, f"Duplicate model name: {name}"
            cubes[name] = (path, cube)
        for view in document.get("views", []):
            name = view["name"]
            assert name not in cubes and name not in views, f"Duplicate model name: {name}"
            views[name] = (path, view)

    assert len(cubes) == EXPECTED_CUBES, f"Expected {EXPECTED_CUBES} cubes, got {len(cubes)}"
    assert len(views) == EXPECTED_VIEWS, f"Expected {EXPECTED_VIEWS} views, got {len(views)}"

    joins: dict[str, set[str]] = {}
    members: dict[str, set[str]] = {}
    member_definitions: dict[str, dict[str, dict]] = {}
    for name, (path, cube) in cubes.items():
        assert cube.get("public") is False, f"{path}: base cube {name} must be internal"
        assert cube.get("description"), f"{path}: cube {name} missing description"

        cube_dimensions = cube.get("dimensions", [])
        primary_keys = [dimension for dimension in cube_dimensions if dimension.get("primary_key")]
        assert primary_keys, f"{path}: cube {name} has no primary key dimension"

        cube_members: set[str] = set()
        cube_member_definitions: dict[str, dict] = {}
        for member_type in ("dimensions", "measures"):
            for member in cube.get(member_type, []):
                member_name = member["name"]
                assert member_name not in cube_members, f"{path}: duplicate member {member_name}"
                cube_members.add(member_name)
                cube_member_definitions[member_name] = member
                assert member.get("description"), f"{path}: {name}.{member_name} missing description"
        for segment in cube.get("segments", []):
            segment_name = segment["name"]
            assert segment_name not in cube_members, f"{path}: duplicate member {segment_name}"
            cube_members.add(segment_name)
            cube_member_definitions[segment_name] = segment
            assert segment.get("sql"), f"{path}: segment {segment_name} missing SQL"
            assert segment.get("description"), f"{path}: segment {segment_name} missing description"
        members[name] = cube_members
        member_definitions[name] = cube_member_definitions

        cube_joins = set()
        for join in cube.get("joins", []):
            target = join["name"]
            assert target in cubes, f"{path}: join target {target} does not exist"
            assert join.get("relationship") in RELATIONSHIPS, (
                f"{path}: invalid relationship for {name} -> {target}"
            )
            assert join.get("sql"), f"{path}: join {name} -> {target} missing SQL"
            assert target not in cube_joins, f"{path}: duplicate join target {target}"
            cube_joins.add(target)
        joins[name] = cube_joins

    assert not cubes["BaseEncounterContexts"][1].get("measures"), (
        "BaseEncounterContexts must not own measures"
    )
    for clinical_cube in (
        "BaseConditionEvents",
        "BaseMedicationEvents",
        "BaseObservationEvents",
        "BaseProcedureEvents",
    ):
        assert "BaseEncounters" not in joins[clinical_cube], (
            f"{clinical_cube} must use BaseEncounterContexts, not BaseEncounters"
        )

    view_members: dict[str, set[str]] = {}
    exposed_source_measures: set[tuple[str, str]] = set()
    exposed_source_nonmeasures: set[tuple[str, str]] = set()
    public_reference_sources: dict[str, tuple[str, str]] = {}
    for name, (path, view) in views.items():
        assert view.get("description"), f"{path}: view {name} missing description"
        assert view.get("meta", {}).get("ai_context"), f"{path}: view {name} missing ai_context"
        blocks = view.get("cubes", [])
        assert blocks, f"{path}: view {name} has no cube blocks"

        roots = set()
        exposed_members: set[str] = set()
        for block in blocks:
            path_parts = block["join_path"].split(".")
            root = path_parts[0]
            roots.add(root)
            assert root in cubes, f"{path}: unknown root cube {root}"

            current = root
            for target in path_parts[1:]:
                assert target in joins[current], (
                    f"{path}: invalid join path {block['join_path']}; "
                    f"{current} does not join {target}"
                )
                current = target

            includes = block.get("includes")
            assert includes, f"{path}: {block['join_path']} has no includes"
            if includes == "*":
                exposed_members.update(members[current])
                continue
            for include in includes:
                member_name = include if isinstance(include, str) else include["name"]
                assert member_name in members[current], (
                    f"{path}: {member_name} is not a member of terminal cube {current}"
                )
                exposed_name = (
                    member_name if isinstance(include, str) else include.get("alias", member_name)
                )
                source_member = member_definitions[current][member_name]
                effective_title = (
                    source_member.get("title")
                    if isinstance(include, str)
                    else include.get("title", source_member.get("title"))
                )
                effective_description = (
                    source_member.get("description")
                    if isinstance(include, str)
                    else include.get("description", source_member.get("description"))
                )
                assert effective_title, f"{path}: public member {exposed_name} missing title"
                assert effective_description, f"{path}: public member {exposed_name} missing description"
                if source_member in cubes[current][1].get("measures", []):
                    exposed_source_measures.add((current, member_name))
                    assert source_member.get("format"), (
                        f"{path}: public measure {current}.{member_name} missing format"
                    )
                    assert source_member.get("meta", {}).get("ai_context"), (
                        f"{path}: public measure {current}.{member_name} missing ai_context"
                    )
                    assert source_member.get("meta", {}).get("common_questions"), (
                        f"{path}: public measure {current}.{member_name} missing common_questions"
                    )
                    if source_member.get("type") == "number":
                        aggregate_sql = source_member.get("sql", "").upper()
                        assert not re.search(r"\b(SUM|AVG|COUNT|MIN|MAX)\s*\(", aggregate_sql), (
                            f"{path}: calculated measure {current}.{member_name} repeats aggregate SQL"
                        )
                assert exposed_name not in exposed_members, (
                    f"{path}: duplicate exposed member {exposed_name}"
                )
                sql_alias = f"{to_snake_case(name)}__{to_snake_case(exposed_name)}"
                assert len(sql_alias) <= 63, (
                    f"{path}: generated PostgreSQL alias exceeds 63 characters: {sql_alias}"
                )
                exposed_members.add(exposed_name)
                public_reference_sources[f"{name}.{exposed_name}"] = (current, member_name)
                if source_member not in cubes[current][1].get("measures", []):
                    exposed_source_nonmeasures.add((current, member_name))

        assert len(roots) == 1, f"{path}: view {name} mixes multiple root grains: {roots}"
        view_members[name] = exposed_members

    def validate_public_member(reference: str, source: str) -> None:
        view_name, separator, member_name = reference.partition(".")
        assert separator and view_name in view_members, f"{source}: unknown view in {reference}"
        assert member_name in view_members[view_name], f"{source}: unknown member {reference}"

    metric_catalog = yaml.safe_load(
        (ROOT / "metadata" / "metric_catalog.yml").read_text(encoding="utf-8")
    )
    metric_count = 0
    metric_references: set[str] = set()
    ratio_aggregations = {"ratio", "ratio_of_sums"}
    for group in metric_catalog["metric_groups"]:
        assert group.get("owner"), "metric_catalog.yml: metric group missing owner"
        assert group.get("source"), "metric_catalog.yml: metric group missing source"
        assert group.get("source_grain"), "metric_catalog.yml: metric group missing source_grain"
        assert group.get("evidence"), "metric_catalog.yml: metric group missing evidence"
        for metric in group["metrics"]:
            validate_public_member(metric["member"], "metric_catalog.yml")
            metric_references.add(metric["member"])
            for field in ("name", "display_name", "definition", "aggregation", "additivity"):
                assert metric.get(field), f"metric_catalog.yml: {metric.get('name')} missing {field}"
            if metric["aggregation"] in ratio_aggregations:
                for field in ("numerator", "denominator", "zero_denominator"):
                    assert field in metric, (
                        f"metric_catalog.yml: ratio {metric['name']} missing {field}"
                    )
                source_cube, source_member_name = public_reference_sources[metric["member"]]
                ratio_sql = member_definitions[source_cube][source_member_name].get("sql", "")
                assert "NULLIF" in ratio_sql, (
                    f"{source_cube}.{source_member_name} must return NULL for zero denominator"
                )
            metric_count += 1
    assert metric_count == 57, f"Expected 57 public metric contracts, got {metric_count}"
    assert len(exposed_source_measures) == 57, (
        f"Expected 57 exposed source measures, got {len(exposed_source_measures)}"
    )
    metric_document = (ROOT / "docs" / "metric-catalog.md").read_text(encoding="utf-8")
    documented_metrics = set(
        re.findall(r"`([A-Z][A-Za-z0-9]+\.[a-z][A-Za-z0-9]+)`", metric_document)
    )
    assert documented_metrics == metric_references, (
        "docs/metric-catalog.md must document exactly all 57 public metric contracts"
    )

    dimension_catalog = yaml.safe_load(
        (ROOT / "metadata" / "dimension_catalog.yml").read_text(encoding="utf-8")
    )
    dimension_count = 0
    cataloged_dimension_sources: set[tuple[str, str]] = set()
    for group in dimension_catalog["dimension_groups"]:
        assert group.get("domain"), "dimension_catalog.yml: dimension group missing domain"
        assert group.get("evidence"), "dimension_catalog.yml: dimension group missing evidence"
        for dimension in group["dimensions"]:
            validate_public_member(dimension["member"], "dimension_catalog.yml")
            for field in ("display_name", "definition", "type"):
                assert dimension.get(field), (
                    f"dimension_catalog.yml: {dimension.get('member')} missing {field}"
                )
            cataloged_dimension_sources.add(public_reference_sources[dimension["member"]])
            dimension_count += 1
    assert cataloged_dimension_sources == exposed_source_nonmeasures, (
        "dimension_catalog.yml does not cover every canonical public dimension/segment source: "
        f"missing={sorted(exposed_source_nonmeasures - cataloged_dimension_sources)}"
    )

    questions = yaml.safe_load(
        (ROOT / "metadata" / "question_examples.yml").read_text(encoding="utf-8")
    )
    for question in questions["questions"]:
        for member in question.get("measures", []) + question.get("dimensions", []):
            validate_public_member(member, f"question_examples.yml:{question['id']}")
        if time_dimension := question.get("time_dimension"):
            validate_public_member(
                time_dimension["member"], f"question_examples.yml:{question['id']}"
            )
    assert len(questions["questions"]) >= 32, (
        f"Expected at least 32 supported question examples, got {len(questions['questions'])}"
    )

    rest_examples = json.loads(
        (ROOT / "examples" / "rest" / "phase1_queries.json").read_text(encoding="utf-8")
    )
    assert len(rest_examples["queries"]) >= 12, "Expected at least 12 REST examples"
    for example in rest_examples["queries"]:
        query = example.get("query")
        if query is None:
            assert example.get("supported") is False and example.get("reason"), (
                f"REST example {example['id']} without query must explain why it is unsupported"
            )
            continue
        references = query.get("measures", []) + query.get("dimensions", [])
        references += [item["dimension"] for item in query.get("timeDimensions", [])]
        references += [item["member"] for item in query.get("filters", [])]
        for reference in references:
            validate_public_member(reference, f"phase1_queries.json:{example['id']}")

    expected = yaml.safe_load(
        (ROOT / "tests" / "semantic" / "expected_members.yml").read_text(
            encoding="utf-8"
        )
    )
    assert set(expected["internal_cubes"]) == set(cubes), (
        "expected_members.yml internal cube inventory is stale"
    )
    for view_name, contract in expected["public_views"].items():
        assert view_name in view_members, f"expected_members.yml: unknown view {view_name}"
        required = set(contract.get("required_measures", [])) | set(
            contract.get("required_dimensions", [])
        )
        assert required <= view_members[view_name], (
            f"expected_members.yml: {view_name} missing {required - view_members[view_name]}"
        )
        assert len(view_members[view_name]) == contract["member_count"], (
            f"expected_members.yml: {view_name} member count changed"
        )
        member_hash = hashlib.sha256(
            "\n".join(sorted(view_members[view_name])).encode("utf-8")
        ).hexdigest()
        assert member_hash == contract["member_contract_sha256"], (
            f"expected_members.yml: {view_name} exact member contract changed"
        )

    model_text = "\n".join(path.read_text(encoding="utf-8") for path, _ in documents)
    forbidden_access_tokens = ("access_policy", "security_context", "securityContext", "mask:")
    for token in forbidden_access_tokens:
        assert token not in model_text, f"Demo semantic model must not contain {token}"
    cube_config = (ROOT / "cube" / "cube.js").read_text(encoding="utf-8")
    assert "queryRewrite" not in cube_config, "Demo cube.js must not implement queryRewrite access blocking"

    reconciliation_sql = (
        ROOT / "tests" / "semantic" / "phase1_reconciliation.sql"
    ).read_text(encoding="utf-8")
    reconciliation_members = re.findall(
        r"SELECT\s+'([A-Za-z][A-Za-z0-9]*\.[A-Za-z][A-Za-z0-9]*)'",
        reconciliation_sql,
    )
    assert reconciliation_members, "phase1_reconciliation.sql has no Cube member mappings"
    for reference in reconciliation_members:
        validate_public_member(reference, "phase1_reconciliation.sql")

    print(
        f"Semantic model validation passed: {len(cubes)} cubes, "
        f"{len(views)} views, {len(documents)} model files, "
        f"{metric_count} metric contracts, {dimension_count} dimension contracts."
    )


if __name__ == "__main__":
    validate()
