#!/usr/bin/env bash
# Owner-run, one-time trust configuration for the Angel Leaf Firebase publisher.
# No service-account keys, user credentials, or billing changes.
set -euo pipefail
project=angelleaf
number=835432766395
repo_id=1447599388
owner_id=333413199
pool=angel-leaf-release
provider=github
repo=unders73/angel-leaf-website
branch=firebase-publishing-check
workflow="$repo/.github/workflows/publish-angel-leaf.yml@refs/heads/$branch"
issuer=https://token.actions.githubusercontent.com
mapping='google.subject=assertion.repository_id'
condition="assertion.repository_owner_id=='$owner_id' && assertion.repository_id=='$repo_id' && assertion.ref=='refs/heads/$branch' && assertion.workflow_ref=='$workflow' && assertion.event_name=='push'"
member="principal://iam.googleapis.com/projects/$number/locations/global/workloadIdentityPools/$pool/subject/$repo_id"
opts=(--project="$project" --location=global)
describe_provider() {
  gcloud iam workload-identity-pools providers describe "$provider" "${opts[@]}" --workload-identity-pool="$pool" --format=json
}
[[ $(gcloud projects describe "$project" --format='value(projectNumber)') == "$number" ]] || { echo 'Project number mismatch. Stopped.'; exit 1; }
gcloud services enable iam.googleapis.com sts.googleapis.com --project="$project" --quiet
if ! gcloud iam workload-identity-pools describe "$pool" "${opts[@]}" --format='value(name)' >/dev/null 2>&1; then
  gcloud iam workload-identity-pools create "$pool" "${opts[@]}" --display-name='Angel Leaf releases' --description='Only the Angel Leaf GitHub publishing workflow'
fi
if ! describe_provider >/dev/null 2>&1; then
  gcloud iam workload-identity-pools providers create-oidc "$provider" "${opts[@]}" --workload-identity-pool="$pool" --display-name='Angel Leaf GitHub publisher' --issuer-uri="$issuer" --attribute-mapping="$mapping" --attribute-condition="$condition"
fi
# Refuse to grant permissions to a pre-existing pool with different trust settings.
all_providers=$(gcloud iam workload-identity-pools providers list "${opts[@]}" --workload-identity-pool="$pool" --format='value(name)')
[[ "$all_providers" == "projects/$number/locations/global/workloadIdentityPools/$pool/providers/$provider" ]] || { echo 'Unexpected provider list. Stopped before granting access.'; exit 1; }
describe_provider | python3 -c 'import sys,json; p=json.load(sys.stdin); ok=p.get("state")=="ACTIVE" and not p.get("disabled") and p.get("oidc",{}).get("issuerUri")==sys.argv[1] and not p.get("oidc",{}).get("allowedAudiences") and p.get("attributeMapping")=={"google.subject":"assertion.repository_id"} and p.get("attributeCondition")==sys.argv[2]; sys.exit(0 if ok else "Unexpected provider settings. No permissions granted.")' "$issuer" "$condition"
for role in roles/firebasehosting.admin roles/serviceusage.apiKeysViewer; do
  gcloud projects add-iam-policy-binding "$project" --member="$member" --role="$role" --condition=None --quiet --format='none'
done
echo 'Angel Leaf publishing connection configured. Return to ChatGPT for the live access check.'
