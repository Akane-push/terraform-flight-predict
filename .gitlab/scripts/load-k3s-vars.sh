# shellcheck shell=bash
vault_to_tf_var lufth_client_id       flight-predict/lufth-credentials Lufth_client_id
vault_to_tf_var lufth_client_secret   flight-predict/lufth-credentials Lufth_client_secret
vault_to_tf_var lufth_grant_type      flight-predict/lufth-credentials Lufth_grant_type
vault_to_tf_var grafana_user          flight-predict/grafana user
vault_to_tf_var grafana_pass          flight-predict/grafana password
vault_to_tf_var gitlab_registry_user  flight-predict/gitlab-secrets gitlab_registry_user
vault_to_tf_var gitlab_registry_token flight-predict/gitlab-secrets gitlab_registry_token
vault_to_tf_var auth_api_key          flight-predict/auth-api AUTH_API_KEY
