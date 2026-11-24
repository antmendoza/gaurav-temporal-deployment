# Logs in to AWS and points this terminal's kubectl at the EKS cluster:
#   source ./login_aws.sh
# Not executable on purpose: run as ./login_aws.sh, the exports would die with the child shell.

export AWS_PROFILE=temporal-euw3
export AWS_REGION=eu-west-3

aws sts get-caller-identity >/dev/null 2>&1 || aws sso login
# Only ~/.kube/config-aws is written, and its current context is always EKS. kubectl takes the
# current context from the first file, so a login in another terminal can't switch this one, and
# the GKE context stays reachable with --context.
aws eks update-kubeconfig --name temporal-dev-antonio --region "$AWS_REGION" \
  --role-arn arn:aws:iam::238858505976:role/temporal-dev-antonio-eks-admin \
  --kubeconfig "$HOME/.kube/config-aws"
export KUBECONFIG="$HOME/.kube/config-aws:$HOME/.kube/config-gcp"

# iTerm2: "AWS" badge and an orange tab, so this pane is easy to tell apart from the GCP one.
if [ "${TERM_PROGRAM:-}" = iTerm.app ]; then
  printf '\e]1337;SetBadgeFormat=%s\a' "$(printf AWS | base64)"
  printf '\e]6;1;bg;red;brightness;255\a\e]6;1;bg;green;brightness;153\a\e]6;1;bg;blue;brightness;0\a'
fi
