# Logs in to GCP and points this terminal's kubectl at the GKE cluster:
#   source ./login_gcp.sh
# Not executable on purpose: run as ./login_gcp.sh, the exports would die with the child shell.

export TF_VAR_project_id=dse-demos

gcloud auth print-access-token >/dev/null 2>&1 || gcloud auth login
gcloud auth application-default print-access-token >/dev/null 2>&1 || gcloud auth application-default login
gcloud config set project "$TF_VAR_project_id"
# Only ~/.kube/config-gcp is written, and its current context is always GKE. kubectl takes the
# current context from the first file, so a login in another terminal can't switch this one, and
# the EKS context stays reachable with --context.
KUBECONFIG="$HOME/.kube/config-gcp" gcloud container clusters get-credentials temporal-dev-antonio \
  --region europe-west1 --project "$TF_VAR_project_id"
export KUBECONFIG="$HOME/.kube/config-gcp:$HOME/.kube/config-aws"

# iTerm2: "GCP" badge and a blue tab, so this pane is easy to tell apart from the AWS one.
if [ "${TERM_PROGRAM:-}" = iTerm.app ]; then
  printf '\e]1337;SetBadgeFormat=%s\a' "$(printf GCP | base64)"
  printf '\e]6;1;bg;red;brightness;66\a\e]6;1;bg;green;brightness;133\a\e]6;1;bg;blue;brightness;244\a'
fi
