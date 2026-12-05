#!/usr/bin/env bash
# Run as the Angel Leaf owner only if approving a dedicated, keyless Hosting identity.
set -euo pipefail
project=angelleaf
number=835432766395
pool=angel-leaf-release
name=angel-leaf-hosting-release
email="$name@$project.iam.gserviceaccount.com"
description='Dedicated keyless identity for the approved Angel Leaf GitHub Hosting workflow'
principal="principal://iam.googleapis.com/projects/$number/locations/global/workloadIdentityPools/$pool/subject/1447599388"
condition="assertion.repository_owner_id=='333413199' && assertion.repository_id=='1447599388' && assertion.ref=='refs/heads/firebase-publishing-check' && assertion.workflow_ref=='unders73/angel-leaf-website/.github/workflows/publish-angel-leaf.yml@refs/heads/firebase-publishing-check' && assertion.event_name=='push'"
[[ $(gcloud projects describe "$project" --format='value(projectNumber)') == "$number" ]]
opts=(--project="$project" --location=global --workload-identity-pool="$pool")
[[ $(gcloud iam workload-identity-pools providers list "${opts[@]}" --format='value(name)') == "projects/$number/locations/global/workloadIdentityPools/$pool/providers/github" ]]
gcloud iam workload-identity-pools providers describe github "${opts[@]}" --format=json | python3 -c 'import sys,json; p=json.load(sys.stdin); assert p["state"]=="ACTIVE" and not p.get("disabled") and p["oidc"]["issuerUri"]=="https://token.actions.githubusercontent.com" and not p["oidc"].get("allowedAudiences") and p["attributeMapping"]=={"google.subject":"assertion.repository_id"} and p["attributeCondition"]==sys.argv[1], "Unexpected GitHub trust settings"' "$condition"
gcloud services enable iamcredentials.googleapis.com --project="$project" --quiet
if gcloud iam service-accounts describe "$email" --project="$project" --format='value(email)' >/dev/null 2>&1; then
  [[ $(gcloud iam service-accounts describe "$email" --project="$project" --format='value(description)') == "$description" ]] || { echo 'Another identity already has this name. Stopping.'; exit 1; }
else
  gcloud iam service-accounts create "$name" --project="$project" --display-name='Angel Leaf Hosting release' --description="$description"
fi
allowed_roles=(roles/firebasehosting.admin roles/serviceusage.apiKeysViewer roles/serviceusage.serviceUsageConsumer)
gcloud projects get-iam-policy "$project" --format=json | python3 -c 'import sys,json; bindings=json.load(sys.stdin).get("bindings",[]); assigned={b["role"] for b in bindings if "serviceAccount:"+sys.argv[1] in b.get("members",[])}; assert assigned.issubset(set(sys.argv[2:])), "Existing service account has other roles. Stopping."' "$email" "${allowed_roles[@]}"
for role in "${allowed_roles[@]}"; do
  gcloud projects add-iam-policy-binding "$project" --member="serviceAccount:$email" --role="$role" --condition=None --quiet --format=none
done
gcloud iam service-accounts add-iam-policy-binding "$email" --project="$project" --member="$principal" --role=roles/iam.workloadIdentityUser --condition=None --quiet --format=none
for role in roles/firebasehosting.admin roles/serviceusage.apiKeysViewer; do
  exists=$(gcloud projects get-iam-policy "$project" --format=json | python3 -c 'import sys,json; print(any(b["role"]==sys.argv[1] and not b.get("condition") and sys.argv[2] in b.get("members",[]) for b in json.load(sys.stdin)["bindings"]))' "$role" "$principal")
  if [[ "$exists" == True ]]; then
    gcloud projects remove-iam-policy-binding "$project" --member="$principal" --role="$role" --condition=None --quiet --format=none
  fi
done
echo 'Angel Leaf keyless Hosting publisher authorised.'
