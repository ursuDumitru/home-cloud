use axum::{Json, Router, body::Body, extract::MatchedPath, http::Request, routing::get};
use serde::Serialize;
use tower_http::trace::{DefaultOnResponse, TraceLayer};
use tracing::Level;

const LIVENESS_PATH: &str = "/health/live";

/// Builds the HTTP adapter without database, storage, or worker dependencies.
pub(crate) fn router() -> Router {
    // So for this "path" with a "get" req, our router responds with the liveness handler
    Router::new().route(LIVENESS_PATH, get(liveness)).layer(
        TraceLayer::new_for_http()
            .make_span_with(|request: &Request<Body>| {
                let route = request
                    .extensions()
                    .get::<MatchedPath>()
                    .map(MatchedPath::as_str)
                    .unwrap_or("unmatched");

                tracing::info_span!(
                    "http_request",
                    method = %request.method(),
                    route
                )
            })
            .on_response(DefaultOnResponse::new().level(Level::INFO)),
    )
}

#[derive(Serialize)]
struct LivenessResponse {
    status: &'static str,
}

/// Reports only that the API process is able to answer an HTTP request.
async fn liveness() -> Json<LivenessResponse> {
    Json(LivenessResponse { status: "alive" })
}

#[cfg(test)]
mod tests {
    use axum::{
        body::Body,
        http::{Method, Request, StatusCode, header::CONTENT_TYPE},
    };
    use http_body_util::BodyExt;
    use serde_json::{Value, json};
    use tower::ServiceExt;

    use super::*;

    #[tokio::test]
    async fn liveness_returns_ok_json() {
        let response = router()
            .oneshot(request(Method::GET, LIVENESS_PATH))
            .await
            .expect("router should answer the liveness request");

        assert_eq!(response.status(), StatusCode::OK);
        assert_eq!(
            response.headers().get(CONTENT_TYPE),
            Some(&"application/json".parse().unwrap())
        );

        let body = response
            .into_body()
            .collect()
            .await
            .expect("liveness body should be readable")
            .to_bytes();
        let value: Value =
            serde_json::from_slice(&body).expect("liveness body should contain valid JSON");

        assert_eq!(value, json!({ "status": "alive" }));
    }

    #[tokio::test]
    async fn liveness_rejects_an_unsupported_method() {
        let response = router()
            .oneshot(request(Method::POST, LIVENESS_PATH))
            .await
            .expect("router should answer the unsupported method request");

        assert_eq!(response.status(), StatusCode::METHOD_NOT_ALLOWED);
    }

    #[tokio::test]
    async fn unknown_route_returns_not_found() {
        let response = router()
            .oneshot(request(Method::GET, "/unknown"))
            .await
            .expect("router should answer the unknown route request");

        assert_eq!(response.status(), StatusCode::NOT_FOUND);
    }

    fn request(method: Method, uri: &str) -> Request<Body> {
        Request::builder()
            .method(method)
            .uri(uri)
            .body(Body::empty())
            .expect("test request should be valid")
    }
}
