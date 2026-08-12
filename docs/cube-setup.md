# Cube Core Setup

## Phiên bản

Project pin image `cubejs/cube:v1.7.18`, được xác nhận active trên Docker Hub cho amd64 và arm64 ngày 2026-08-11.

Cube service được cấp mặc định:

- `CUBE_CPUS=2.0`
- `CUBE_MEMORY_LIMIT=3g`
- `CUBE_MEMORY_RESERVATION=1g`
- `CUBE_SHM_SIZE=1g`
- `CUBE_NODE_OPTIONS=--max-old-space-size=3072`

Model folder được mount read-write vì Cube dev runtime có thể rewrite model folders khi hot reload. Mount read-only gây lỗi `EROFS: read-only file system, rmdir 'model/cubes/reference'`.

Phase 1 chưa có Cube Store service hoặc pre-aggregations, nên `CUBEJS_EXTERNAL_DEFAULT=false`. Nếu bật external pre-aggregation mà không chạy Cube Store, log sẽ lặp lỗi `CubeStore connection failed ... 127.0.0.1:3030`.

`cube/cube.js` không triển khai permission hoặc query blocking trong demo. Base cubes dùng `public: false`; người dùng phân tích qua 8 public views để có field set và join path rõ ràng.

## 1. Cài dependency kiểm tra

Người dùng chạy:

```bash
pip install -r requirements.txt
```

Lệnh cài `pytest`, `PyYAML`, PostgreSQL driver và các dependency ingestion hiện có.

## 2. Kiểm tra model không cần dịch vụ

Người dùng chạy:

```bash
make semantic-static
```

Lệnh parse 26 YAML files và kiểm tra cube/view/member/join contract. Lệnh không kết nối database và không khởi động Docker.

## 3. Chuẩn bị môi trường

Nếu chưa có `.env`, người dùng chạy:

```bash
cp .env.example .env
```

Sau đó đổi `CUBEJS_API_SECRET` nếu môi trường không chỉ dùng local development.

## 4. Build product và quality

Các lệnh sau ghi dữ liệu và chỉ được người dùng chủ động chạy:

```bash
make transform
make quality
```

`make transform` rebuild staging/product core analytics. `make quality` kiểm tra row count, PK, FK logic, date, cost và reconciliation.

## 5. Khởi động dịch vụ

Người dùng chạy:

```bash
make up
```

Lệnh khởi động PostgreSQL, Cube Core và Adminer bằng Docker Compose.

Access points mặc định:

- Cube API: `http://localhost:4000/cubejs-api/v1`
- Cube Playground: `http://localhost:3000`
- Cube readiness: `http://localhost:4000/readyz`
- Adminer: `http://localhost:8080`

## 6. Reconciliation Cube với product

Sau khi product quality và Cube readiness đều pass, người dùng chạy:

```bash
make semantic-test
```

Lệnh bật integration tests, lấy expected values trực tiếp từ PostgreSQL, query Cube REST và so sánh với tolerance 0.0001%.

Kết quả xác minh gần nhất: `32 passed` trên Cube Core `v1.7.18`.

Các test bao gồm:

- Public view/member contract.
- Exact member count và SHA-256 contract cho từng public view.
- Total metric reconciliation.
- Many-to-one dimension breakdown trên mọi domain giữ nguyên additive totals.
- Time grouping theo tháng cho encounter, disease, medication, observation và procedure.
- Ratio reconciliation từ numerator/denominator và zero behavior.
- Distinct patient non-additivity qua nhiều tháng.
- Numeric observation query theo code, unit và value type.

## 7. Troubleshooting

Kiểm tra Cube log:

```bash
make logs-cube
```

Lệnh stream log container Cube; dừng bằng `Ctrl+C`.

Kiểm tra readiness:

```bash
make cube-test
```

Nếu model compile lỗi, chạy `make semantic-static` trước để tìm join path/member sai, sau đó xem Cube log cho lỗi syntax/runtime version-specific.

## 8. Query Guidance

- Dùng một public view cho một câu hỏi.
- Không tự join các public views ở grain khác nhau.
- Với observation numeric, luôn chọn observation code và unit.
- Với “bệnh”, dùng disease measures; với “chẩn đoán”, dùng diagnosis measures.
- Không có metric phase 1 cho readmission, abnormal rate, bed occupancy hoặc total healthcare cost đa fact.
