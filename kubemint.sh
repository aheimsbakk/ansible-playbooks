#!/usr/bin/env bash
#
# kubemint.sh v0.2 — hand an operator a kubeconfig for a k3s cluster over ssh.
#
# Three commands, used in this order:
#
#   create   add the ServiceAccount and its ClusterRoleBinding to the cluster
#   token    mint a short-lived token and print a kubeconfig that uses it
#   delete   remove the ServiceAccount and the ClusterRoleBinding again
#
# The API server is never contacted from this machine: every kubectl call runs
# over ssh on the target host, so ssh is the only port the controller needs
# open. k3s exposes port 6443 to cluster addresses only, so a minted kubeconfig
# works from a cluster node, not from the controller.
#
# Run ./kubemint.sh -h for options, examples, and exit codes.
#
set -euo pipefail

# Written output holds a bearer token, so create files private from the start.
umask 077

# ---------- defaults: edit here -----------------------------------------------
DURATION="1h"             # -t  token lifetime; kubectl accepts 10m through 1y
NAMESPACE="kube-system"   # -N  namespace holding the ServiceAccount
PORT="6443"               #      API server port
ROLE="cluster-admin"      #      ClusterRole bound to the ServiceAccount
SSH_OPTS=${SSH_OPTS:--o BatchMode=yes -o ConnectTimeout=5}
# ------------------------------------------------------------------------------

DRY_RUN=0
OUT=""

die() { printf 'kubemint.sh: %s\n' "$*" >&2; exit 1; }

usage() {
  cat <<EOF
kubemint.sh v0.2 — mint kubeconfigs for a k3s cluster over ssh

Usage: kubemint.sh [OPTIONS] COMMAND SSH_TARGET SERVICE_ACCOUNT

Options must come before COMMAND.

Commands
  create   Apply a ServiceAccount named SERVICE_ACCOUNT and a ClusterRoleBinding
           that binds it to the ClusterRole '${ROLE}'. Run this once per identity.
  token    Mint a token for the ServiceAccount (lifetime -t) and print a
           kubeconfig that uses it. The ServiceAccount must already exist.
  delete   Remove the ClusterRoleBinding and the ServiceAccount. Tokens
           already minted keep authenticating until they expire, but with no
           permissions; only rotating the service-account signing key
           invalidates them outright.

Options
  -t DURATION   Token lifetime for 'token'          (default: ${DURATION})
  -N NAMESPACE  Namespace of the ServiceAccount     (default: ${NAMESPACE})
  -n            Dry run: print what would happen, change nothing. Works with
                every command.
  -o OUTFILE    Write the kubeconfig to OUTFILE with mode 0600 (default:
                print to stdout)
  -h            Show this help

Examples
  ./kubemint.sh create root@k3s-cp1 ci-bot              # create the identity
  ./kubemint.sh -t 8h token root@k3s-cp1 ci-bot         # one workday of access
  ./kubemint.sh -o ci.kubeconfig token root@k3s-cp1 ci-bot
  ./kubemint.sh delete root@k3s-cp1 ci-bot              # tear the identity down

Exit codes
  0  the command did what it says
  1  bad arguments, unreachable host, or a failed kubectl call
EOF
}

while getopts ":t:N:no:h" opt; do
  case "$opt" in
    t) DURATION=$OPTARG ;;
    N) NAMESPACE=$OPTARG ;;
    n) DRY_RUN=1 ;;
    o) OUT=$OPTARG ;;
    h) usage; exit 0 ;;
    \?) usage >&2; die "unknown option -$OPTARG" ;;
    :)  usage >&2; die "option -$OPTARG needs a value" ;;
  esac
done
shift $((OPTIND - 1))

if [ $# -ne 3 ]; then usage >&2; exit 1; fi
COMMAND=$1
SSH_TARGET=$2
SA=$3

# Only these character sets can reach the remote shell. That restriction is
# what makes it safe to name ServiceAccounts and namespaces inside the ssh
# command strings below; kubectl would reject anything else anyway, but
# rejecting here stops a broken name from being sent at all.
NAME_RE='^[a-z0-9]([-a-z0-9.]{0,251}[a-z0-9])?$'
LABEL_RE='^[a-z0-9]([-a-z0-9]{0,61}[a-z0-9])?$'
[[ $SA =~ $NAME_RE ]] || die "invalid service account name '$SA' (lowercase letters, digits, '-', '.')"
[[ $NAMESPACE =~ $LABEL_RE ]] || die "invalid namespace '$NAMESPACE' (lowercase letters, digits, '-')"
[[ $DURATION =~ ^[0-9]+([smhd])$ ]] || die "invalid duration '$DURATION' (examples: 30m, 1h, 12h)"
[[ $PORT =~ ^[0-9]+$ ]] || die "invalid port '$PORT'"
[[ $SSH_TARGET =~ ^([A-Za-z0-9._-]+@)?[A-Za-z0-9._-]+$ ]] || die "invalid ssh target '$SSH_TARGET'"

HOST=${SSH_TARGET#*@}
SERVER="https://${HOST}:${PORT}"

read -r -a ssh_args <<<"$SSH_OPTS"

# Run one kubectl command remotely. The command string is built here on
# purpose, and it is safe because SERVICE_ACCOUNT, NAMESPACE, DURATION and
# SSH_TARGET are validated above to alphabets that carry no shell
# metacharacters.
# shellcheck disable=SC2029
kube() { ssh "${ssh_args[@]}" "$SSH_TARGET" "$1"; }

manifest() {
  cat <<EOF
apiVersion: v1
kind: ServiceAccount
metadata:
  name: ${SA}
  namespace: ${NAMESPACE}
---
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRoleBinding
metadata:
  name: ${SA}
subjects:
  - kind: ServiceAccount
    name: ${SA}
    namespace: ${NAMESPACE}
roleRef:
  kind: ClusterRole
  name: ${ROLE}
  apiGroup: rbac.authorization.k8s.io
EOF
}

# ssh exits 255 on its own failures; anything else is kubectl refusing the
# request. Telling them apart matters, because a missing identity and an
# unreachable host need different fixes.
require_sa() {
  local out rc=0
  out=$(kube "kubectl get serviceaccount '${SA}' -n '${NAMESPACE}'" 2>&1) || rc=$?
  case "$rc" in
    0) return 0 ;;
    255) die "ssh to ${SSH_TARGET} failed: $(printf '%s\n' "$out" | head -n 1)" ;;
    *) die "serviceaccount '${SA}' not found in namespace '${NAMESPACE}'. Create it first: ./kubemint.sh create ${SSH_TARGET} ${SA}" ;;
  esac
}

# The CA that the node's own admin kubeconfig trusts, so this works whatever
# the k3s file layout is.
get_ca() {
  local ca
  ca=$(kube "kubectl config view --raw -o 'jsonpath={.clusters[0].cluster.certificate-authority-data}'") ||
    die "remote kubectl failed on ${SSH_TARGET}"
  [ -n "$ca" ] || die "empty CA in the remote kubeconfig on ${SSH_TARGET}"
  printf '%s' "$ca"
}

emit() {
  if [ -n "$OUT" ]; then
    [ -e "$OUT" ] && printf 'kubemint.sh: overwriting %s\n' "$OUT" >&2
    cat >"$OUT"
    chmod 600 "$OUT"
    printf 'kubemint.sh: wrote %s (mode 0600)\n' "$OUT" >&2
  else
    cat
  fi
}

write_kubeconfig() {
  local token=$1 ca=$2
  {
    echo "apiVersion: v1"
    echo "kind: Config"
    echo "preferences: {}"
    echo "clusters:"
    echo "  - name: ${HOST}"
    echo "    cluster:"
    echo "      server: ${SERVER}"
    echo "      certificate-authority-data: ${ca}"
    echo "contexts:"
    echo "  - name: ${SA}@${HOST}"
    echo "    context:"
    echo "      cluster: ${HOST}"
    echo "      user: ${SA}"
    echo "      namespace: ${NAMESPACE}"
    echo "current-context: ${SA}@${HOST}"
    echo "users:"
    echo "  - name: ${SA}"
    echo "    user:"
    echo "      token: ${token}"
  } | emit
}

case "$COMMAND" in
  create)
    if [ "$DRY_RUN" = 1 ]; then
      printf 'kubemint.sh: dry run — would apply this to %s:\n' "$SSH_TARGET" >&2
      manifest
      exit 0
    fi
    manifest | kube "kubectl apply -f -" || die "kubectl apply failed on ${SSH_TARGET}"
    # The apply can report success while RBAC silently fails to land, so
    # check both objects really exist before telling the operator to proceed.
    kube "kubectl get serviceaccount '${SA}' -n '${NAMESPACE}' >/dev/null" ||
      die "serviceaccount '${SA}' is missing after apply"
    kube "kubectl get clusterrolebinding '${SA}' >/dev/null" ||
      die "clusterrolebinding '${SA}' is missing after apply"
    printf 'kubemint.sh: created %s in %s and bound it to %s\n' "$SA" "$NAMESPACE" "$ROLE" >&2
    ;;

  token)
    if [ "$DRY_RUN" = 1 ]; then
      require_sa
      printf 'kubemint.sh: dry run — would run on %s:\n' "$SSH_TARGET" >&2
      printf '  kubectl create token %s -n %s --duration=%s\n' "$SA" "$NAMESPACE" "$DURATION" >&2
      printf '  kubectl config view --raw -o jsonpath={.clusters[0].cluster.certificate-authority-data}\n' >&2
      printf 'kubemint.sh: would write the kubeconfig for %s@%s to %s (mode 0600)\n' \
        "$SA" "$HOST" "${OUT:-stdout}" >&2
      exit 0
    fi
    require_sa
    token=$(kube "kubectl create token '${SA}' -n '${NAMESPACE}' --duration='${DURATION}'") ||
      die "kubectl create token failed on ${SSH_TARGET}"
    [ -n "$token" ] || die "kubectl returned an empty token from ${SSH_TARGET}"
    write_kubeconfig "$token" "$(get_ca)"
    printf 'kubemint.sh: token for %s valid %s; it cannot be revoked, it expires\n' "$SA" "$DURATION" >&2
    ;;

  delete)
    # Existence is checked quietly so the operator reads our message instead
    # of kubectl's NotFound errors.
    binding=no
    if kube "kubectl get clusterrolebinding '${SA}' >/dev/null 2>&1"; then binding=yes; fi
    account=no
    if kube "kubectl get serviceaccount '${SA}' -n '${NAMESPACE}' >/dev/null 2>&1"; then account=yes; fi
    if [ "$binding" = no ] && [ "$account" = no ]; then
      printf 'kubemint.sh: nothing to delete for %s in %s\n' "$SA" "$NAMESPACE" >&2
      exit 0
    fi
    if [ "$DRY_RUN" = 1 ]; then
      printf 'kubemint.sh: dry run — would delete from %s:\n' "$SSH_TARGET" >&2
      [ "$binding" = yes ] && printf '  clusterrolebinding/%s\n' "$SA" >&2
      [ "$account" = yes ] && printf '  serviceaccount/%s (namespace %s)\n' "$SA" "$NAMESPACE" >&2
      exit 0
    fi
    kube "kubectl delete clusterrolebinding '${SA}' --ignore-not-found" ||
      die "could not delete clusterrolebinding '${SA}'"
    kube "kubectl delete serviceaccount '${SA}' -n '${NAMESPACE}' --ignore-not-found" ||
      die "could not delete serviceaccount '${SA}'"
    printf 'kubemint.sh: deleted clusterrolebinding/%s and serviceaccount/%s\n' "$SA" "$SA" >&2
    printf 'kubemint.sh: tokens already minted still authenticate until they expire, with no permissions\n' >&2
    ;;

  *)
    usage >&2
    die "unknown command '$COMMAND' (use create, token, or delete)"
    ;;
esac
