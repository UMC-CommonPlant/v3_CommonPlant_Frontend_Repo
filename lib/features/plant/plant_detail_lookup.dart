import 'package:commonplant_frontend/core/network/api_exception.dart';

/// 필수 상세 조회가 성공한 뒤 이름과 장소를 보충할 때만 적용한다.
bool canSkipPlantDetailLookup(ApiException error) =>
    !error.requiresReauthentication &&
    error.kind != ApiFailureKind.unauthenticated &&
    error.kind != ApiFailureKind.cancelled &&
    error.kind != ApiFailureKind.certificate;
