/// 생성 요청 한 건에만 전달한다. Dio의 공통 헤더에는 저장하지 않는다.
Map<String, String>? idempotencyHeaders(String? key) =>
    key == null ? null : {'Idempotency-Key': key};
