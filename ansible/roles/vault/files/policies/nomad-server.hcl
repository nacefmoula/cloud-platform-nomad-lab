# Allow tokens to look up their own properties
path "auth/token/lookup-self" {
  capabilities = ["read"]
}

# Allow tokens to renew themselves (CRUCIAL for Nomad Server)
path "auth/token/renew-self" {
  capabilities = ["update"]
}

# Allow tokens to revoke themselves
path "auth/token/revoke-self" {
  capabilities = ["update"]
}

# Allow creating tokens from the 'nomad-cluster' role
path "auth/token/create/nomad-cluster" {
  capabilities = ["update"]
}

# Allow looking up token roles
path "auth/token/roles/nomad-cluster" {
  capabilities = ["read"]
}

# Allow revoking tokens created by Nomad allocations
path "auth/token/revoke-accessor" {
  capabilities = ["update"]
}

# Allow capabilities lookup
path "sys/capabilities-self" {
  capabilities = ["update"]
}
