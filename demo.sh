#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export KUBECONFIG="$PWD/.campus-config"
k(){ kubectl --context kind-campus -n campus "$@"; }
waitroll(){ k rollout status deployment/campus --timeout=120s; }
image(){ k set image deployment/campus campus=campus-schedule:"$1"; }
request(){ k exec client -- curl -fsS -m 3 http://campus/api/info; echo; }
case "${1:-}" in
prepare)
  for cmd in kind docker kubectl python3; do command -v "$cmd"; done
  docker info >/dev/null
  for v in 1.0 2.0 3.0; do docker build --build-arg VERSION="$v" -t campus-schedule:"$v" .; done
  docker pull curlimages/curl:8.12.1
  if kind get clusters | grep -qx campus; then
    [[ -s "$KUBECONFIG" ]] || { echo "Имя campus уже занято другим стендом"; exit 1; }
  else
    kind create cluster --name campus --config k8s/kind.yaml --kubeconfig "$KUBECONFIG" --wait 120s
  fi
  chmod 600 "$KUBECONFIG"
  kind load docker-image campus-schedule:1.0 campus-schedule:2.0 campus-schedule:3.0 curlimages/curl:8.12.1 --name campus
  k get namespace campus >/dev/null 2>&1 || k create namespace campus
  kubectl config set-context kind-campus --namespace=campus
  k apply -f k8s/client.yaml
  k wait --for=condition=Ready pod/client --timeout=90s
  k get nodes;;
start) k apply -f deployment.yaml -f service.yaml; k scale deployment campus --replicas=1; waitroll;;
scale) k scale deployment campus --replicas=3; waitroll;;
watch) k get pods -l app=campus -o wide -w;;
traffic) while true; do request || echo "Ошибка"; sleep 1; done;;
delete-one)
  [[ $(k get deploy campus -o jsonpath='{.status.readyReplicas}') == 3 ]] || { echo "Нужны три готовые реплики"; exit 1; }
  pod=$(k get pods -l app=campus -o jsonpath='{.items[0].metadata.name}')
  k delete pod "$pod"; waitroll;;
probes) k apply -f k8s/rolling.yaml; waitroll;;
v2) image 2.0; waitroll;;
v3) image 3.0; k get pods;;
diagnose)
  pod=$(k get pods -l app=campus -o jsonpath='{range .items[*]}{.metadata.name}{" "}{.spec.containers[0].image}{"\\n"}{end}' | awk '$2=="campus-schedule:3.0"{print $1;exit}')
  [[ -n "$pod" ]] || { echo "Нет Pod версии 3.0"; exit 1; }
  k describe pod "$pod"; k logs "$pod";;
undo) k rollout undo deployment/campus; waitroll;;
dashboard) python3 dashboard/server.py;;
check)
  run(){ bash demo.sh "$1"; }
  verify(){ for n in {1..15}; do if request | grep -Fq "\"version\":\"$1\""; then return 0; fi; sleep 1; done; return 1; }
  run start; verify 1.0; run scale; run delete-one; run probes; run v2; verify 2.0
  k exec client -- curl -fsS http://campus/api/schedule | grep -q '"room":"'
  run v3
  for n in {1..45}; do
    if run diagnose > .diagnosis 2>&1 && grep -q '503' .diagnosis && grep -q 'Readiness probe failed' .diagnosis; then break; fi; sleep 1
  done
  grep -q 'Readiness probe failed.*503' .diagnosis
  [[ $(k get deploy campus -o jsonpath='{.status.readyReplicas}') == 3 ]]
  verify 2.0; run undo; verify 2.0; run start; verify 1.0; echo "Проверка пройдена";;
*) echo 'prepare start scale watch traffic delete-one probes v2 v3 diagnose undo dashboard check';;
esac
