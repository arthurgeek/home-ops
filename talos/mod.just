set quiet
set shell := ['bash', '-euo', 'pipefail', '-c']
set script-interpreter := ['bash', '-euo', 'pipefail']
set default-list
set default-script

# Day-2 apply/upgrade recipes rely on topf's built-in diff-and-confirm
# prompt; only the destructive reset recipes disable it in favour of just's
# own confirmation.

[doc('Apply Talos config to all nodes (shows a diff and asks first)')]
[group('talos')]
apply:
    topf apply

[arg('mode', pattern='auto|reboot|no-reboot|staged|try')]
[doc('Apply Talos config to a node (shows a diff and asks first)')]
[group('talos')]
apply-node node mode='auto':
    topf apply --nodes-filter "^{{ node }}$" --mode "{{ mode }}"

[doc('Show pending config changes without applying them')]
[group('talos')]
diff:
    topf apply --dry-run

[doc('List all nodes and their current state')]
[group('talos')]
nodes:
    topf nodes

[doc('Render Talos machine configs to ./rendered')]
[group('talos')]
render:
    topf render --output ./rendered

[doc('Save an etcd snapshot from the first control-plane node')]
[group('talos')]
[positional-arguments]
etcd-snapshot path='':
    node="$(yq --exit-status '[.nodes[] | select(.role == "control-plane")][0].ip' topf.yaml)"
    cd {{ quote(invocation_directory()) }}
    path="${1:-{{ justfile_dir() }}/.private/etcd/$(date -u +%Y%m%dT%H%M%SZ).snapshot}"
    if [[ "$path" != /* ]]; then path="$PWD/$path"; fi
    if [[ -e "$path" || -L "$path" ]]; then
        printf 'Snapshot path already exists: %s\n' "$path" >&2
        exit 1
    fi
    umask 077
    destination="$(dirname -- "$path")"
    mkdir -p -- "$destination"
    staging="$(mktemp -d "$destination/.etcd-snapshot.XXXXXX")"
    trap 'rm -f -- "$staging/snapshot"; rmdir -- "$staging"' EXIT
    talosctl --nodes "$node" etcd snapshot "$staging/snapshot"
    ln -- "$staging/snapshot" "$path"
    printf 'Saved etcd snapshot to %s\n' "$path"

[doc('Renew the Talos admin config using the existing secrets bundle')]
[group('talos')]
renew-talosconfig: require-secrets
    tmp="$(mktemp ./talosconfig.XXXXXX)"
    trap 'rm -f -- "$tmp"' EXIT
    topf talosconfig > "$tmp"
    mv -f -- "$tmp" talosconfig

[doc('Renew the Kubernetes admin config using the existing secrets bundle')]
[group('talos')]
renew-kubeconfig: require-secrets
    destination="{{ justfile_dir() }}/kubeconfig"
    tmp="$(mktemp "$destination.XXXXXX")"
    trap 'rm -f -- "$tmp"' EXIT
    topf kubeconfig --validity 8760h > "$tmp"
    mv -f -- "$tmp" "$destination"

[private]
require-secrets:
    if [[ ! -f secrets.sops.yaml ]]; then
        printf 'Restore talos/secrets.sops.yaml before generating admin credentials.\n' >&2
        exit 1
    fi

[confirm("This will destroy your cluster and reset all nodes to maintenance mode — continue? [y/N]")]
[doc('Reset all nodes back to maintenance mode (DESTRUCTIVE)')]
[group('talos')]
reset:
    topf reset --confirm=false

[confirm("This will reset node " + node + " to maintenance mode — continue? [y/N]")]
[doc('Reset a single node back to maintenance mode (DESTRUCTIVE)')]
[group('talos')]
reset-node node:
    topf reset --nodes-filter "^{{ node }}$" --confirm=false

# topf intentionally does not manage Kubernetes upgrades
[doc('Upgrade Kubernetes')]
[group('talos')]
upgrade-k8s:
    talosctl --nodes "$(yq '[.nodes[] | select(.role == "control-plane")][0].ip' topf.yaml)" \
        upgrade-k8s --to "$(yq '.kubernetesVersion' topf.yaml)"

[doc('Upgrade Talos on all nodes, one at a time (asks first)')]
[group('talos')]
upgrade:
    topf upgrade

[doc('Upgrade Talos on a single node (asks first)')]
[group('talos')]
upgrade-node node:
    topf upgrade --nodes-filter "^{{ node }}$"
