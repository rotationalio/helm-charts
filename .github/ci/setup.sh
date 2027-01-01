#!/usr/bin/env bash
# Prepares a kind cluster for `ct install --namespace charts-ci`: installs the
# cluster prerequisites and creates what the ci/all-values.yaml files refer to.
set -euo pipefail

namespace=charts-ci
dir="$(cd "$(dirname "$0")" && pwd)"

# Never write placeholder secrets to a real cluster.
context="$(kubectl config current-context)"
if [[ "$context" != kind-* ]]; then
  echo "refusing to run: context '$context' is not a kind cluster" >&2
  exit 1
fi

# A real cluster already has these, so they are not chart dependencies:
# acme-linode needs cert-manager and the ingresses need the Traefik CRDs.
helm install cert-manager oci://quay.io/jetstack/charts/cert-manager \
  --version v1.22.0 \
  --namespace cert-manager --create-namespace \
  --set crds.enabled=true --wait
helm install traefik-crds traefik-crds \
  --repo https://traefik.github.io/charts \
  --version 1.18.0

kubectl create namespace "$namespace"
kubectl apply --namespace "$namespace" --filename "$dir/fixtures.yaml"

# Keys are generated on each run so that none are committed. Their Secrets have
# names of their own because genoa rewrites the default, quarterdeck-jwks.
keys="$(mktemp -d)"
trap 'rm -rf "$keys"' EXIT

# Quarterdeck signing key: a PEM file, named for its ULID key ID, holding both
# the private and public key.
kid=01JZ0000000000000000000000
openssl genpkey -algorithm ed25519 -out "$keys/private.pem"
openssl pkey -in "$keys/private.pem" -pubout -out "$keys/public.pem"
cat "$keys/private.pem" "$keys/public.pem" > "$keys/$kid.pem"
kubectl create secret generic ci-signing-keys --namespace "$namespace" \
  --from-file="$keys/$kid.pem"
kubectl create secret generic ci-quarterdeck-jwks --namespace "$namespace" \
  --from-literal=authKeys="$kid:/data/jwks/$kid.pem"

# A Google service account file that parses but cannot authenticate.
openssl genpkey -algorithm rsa -pkeyopt rsa_keygen_bits:2048 -out "$keys/google.pem" 2>/dev/null
cat > "$keys/google.json" <<JSON
{
  "type": "service_account",
  "project_id": "placeholder",
  "private_key_id": "placeholder",
  "private_key": "$(awk '{printf "%s\\n", $0}' "$keys/google.pem")",
  "client_email": "ci@placeholder.iam.gserviceaccount.com",
  "client_id": "0",
  "token_uri": "https://oauth2.googleapis.com/token"
}
JSON
# rotational-api
kubectl create secret generic google-service-credentials --namespace "$namespace" \
  --from-file=rotational-service-credentials.json="$keys/google.json"

kubectl rollout status deployment/postgres --namespace "$namespace" --timeout=180s
