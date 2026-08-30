/// Legacy compatibility stub.
///
/// SI PARIK BANGKA no longer uses the old Dio-based ApiClient or APP_BASE_URL.
/// Application data is accessed through FirebaseDataService, while the small
/// server-side-only operations (login verification/custom token and Cloudflare
/// R2 upload) are handled by SecureWebService.
///
/// This file intentionally contains no Dio dependency so extracting this package
/// over an older project will also replace the obsolete api_client.dart and
/// remove its analyzer errors.
@Deprecated('Use FirebaseDataService and SecureWebService instead.')
class ApiClient {
  const ApiClient._();
}
