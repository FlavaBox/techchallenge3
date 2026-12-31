# Run once in every new Ubuntu terminal: source ansible/setup.sh
source ~/.venvs/tc3/bin/activate

# Hide a harmless warning from one of Ansible's own Python libraries.
export PYTHONWARNINGS="ignore:DSA is deprecated"

ANSIBLE_CONFIG="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/ansible.cfg"
export ANSIBLE_CONFIG

ANSIBLE_BUCKET="$(aws s3api list-buckets --prefix techchallenge3-ansible- \
  --query 'Buckets[0].Name' --output text)"
export ANSIBLE_BUCKET

if [[ "$ANSIBLE_BUCKET" == techchallenge3-ansible-* ]]; then
  echo "Ready. Ansible bucket found."
else
  echo "Ansible bucket not found. Check your AWS sign-in and that Terraform has run."
fi
