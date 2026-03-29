#!/bin/bash
# =============================================================
# exemplos/pipeline_completo.sh
# Databricks CLI — Pipeline Completo End-to-End
#
# Cenário real:
#   Automatizar um pipeline de dados no Databricks que:
#     1. Verifica se o cluster está disponível
#     2. Faz upload dos scripts para o DBFS
#     3. Executa o job de processamento
#     4. Monitora a execução
#     5. Faz o download do log de resultado
#
# Ideal para: CI/CD, pipelines de deploy, automação DataOps
# =============================================================

set -e

# =============================================================
# CONFIGURAÇÕES
# =============================================================
PERFIL="--profile producao"
JOB_ID="${DATABRICKS_JOB_ID:-123}"    # ID do job a executar
SCRIPT_LOCAL="./notebooks/processar_dados.py"
SCRIPT_DBFS="dbfs:/FileStore/scripts/etl/processar_dados.py"

# Parâmetros do job (override de parâmetros)
DATA_INICIO=$(date -d "1 day ago" '+%Y-%m-%d')
DATA_FIM=$(date '+%Y-%m-%d')

echo "============================================="
echo "PIPELINE DATABRICKS — $(date '+%Y-%m-%d %H:%M:%S')"
echo "============================================="
echo "Ambiente: produção"
echo "Job ID: $JOB_ID"
echo "Período: $DATA_INICIO a $DATA_FIM"
echo ""

# =============================================================
# PASSO 1 — VERIFICAR AUTENTICAÇÃO
# =============================================================
echo "[1/5] Verificando autenticação..."

if ! databricks clusters list $PERFIL &>/dev/null; then
    echo "ERRO: Não foi possível conectar ao workspace Databricks."
    echo "Verifique o arquivo ~/.databrickscfg"
    exit 1
fi

echo "✓ Conectado ao workspace Databricks"

# =============================================================
# PASSO 2 — ATUALIZAR SCRIPTS NO DBFS
# =============================================================
echo ""
echo "[2/5] Atualizando scripts no DBFS..."

if [ -f "$SCRIPT_LOCAL" ]; then
    databricks fs cp --overwrite $SCRIPT_LOCAL $SCRIPT_DBFS $PERFIL
    echo "✓ Script atualizado: $SCRIPT_DBFS"
else
    echo "AVISO: Script local não encontrado: $SCRIPT_LOCAL"
    echo "Usando versão já existente no DBFS..."
fi

# =============================================================
# PASSO 3 — EXECUTAR O JOB
# =============================================================
echo ""
echo "[3/5] Disparando o job $JOB_ID..."

RUN_RESPONSE=$(databricks jobs run-now $PERFIL \
  --job-id $JOB_ID \
  --notebook-params "{\"data_inicio\": \"$DATA_INICIO\", \"data_fim\": \"$DATA_FIM\"}" \
  2>/dev/null)

RUN_ID=$(echo $RUN_RESPONSE | python3 -c "
import sys, json
data = json.load(sys.stdin)
print(data.get('run_id', ''))
" 2>/dev/null)

if [ -z "$RUN_ID" ]; then
    echo "ERRO: Falha ao disparar o job."
    echo "Resposta: $RUN_RESPONSE"
    exit 1
fi

echo "✓ Job iniciado! Run ID: $RUN_ID"
echo ""
echo "URL de monitoramento (abra no navegador):"
WORKSPACE_URL=$(grep host ~/.databrickscfg 2>/dev/null | head -1 | awk '{print $3}')
echo "  ${WORKSPACE_URL}/#job/$JOB_ID/run/$RUN_ID"

# =============================================================
# PASSO 4 — MONITORAR A EXECUÇÃO
# =============================================================
echo ""
echo "[4/5] Monitorando execução..."
echo "Verificando a cada 30 segundos..."

MAX_ESPERA=3600    # Timeout de 1 hora
INICIO=$(date +%s)
ULTIMO_STATUS=""

while true; do
    AGORA=$(date +%s)
    DECORRIDO=$((AGORA - INICIO))

    if [ $DECORRIDO -gt $MAX_ESPERA ]; then
        echo ""
        echo "TIMEOUT: Job ainda em execução após 1 hora."
        echo "Run ID: $RUN_ID — Verifique manualmente."
        exit 2
    fi

    # Obter status atual
    RUN_INFO=$(databricks runs get $PERFIL --run-id $RUN_ID 2>/dev/null)

    LIFECYCLE=$(echo $RUN_INFO | python3 -c "
import sys, json
data = json.load(sys.stdin)
print(data.get('state', {}).get('life_cycle_state', 'UNKNOWN'))
" 2>/dev/null)

    RESULT=$(echo $RUN_INFO | python3 -c "
import sys, json
data = json.load(sys.stdin)
print(data.get('state', {}).get('result_state', ''))
" 2>/dev/null)

    # Só imprime se o status mudou (evita spam no log)
    if [ "$LIFECYCLE|$RESULT" != "$ULTIMO_STATUS" ]; then
        echo "  [$(date '+%H:%M:%S')] Status: $LIFECYCLE $RESULT (${DECORRIDO}s decorridos)"
        ULTIMO_STATUS="$LIFECYCLE|$RESULT"
    fi

    case $LIFECYCLE in
        "TERMINATED")
            if [ "$RESULT" = "SUCCESS" ]; then
                echo ""
                echo "✓ JOB CONCLUÍDO COM SUCESSO!"
                break
            else
                # Tentar obter detalhes do erro
                ERRO=$(echo $RUN_INFO | python3 -c "
import sys, json
data = json.load(sys.stdin)
state = data.get('state', {})
print(state.get('state_message', 'Sem detalhes de erro.'))
" 2>/dev/null)
                echo ""
                echo "✗ JOB FALHOU!"
                echo "  Resultado: $RESULT"
                echo "  Mensagem:  $ERRO"
                exit 1
            fi
            ;;
        "INTERNAL_ERROR"|"SKIPPED")
            echo ""
            echo "✗ Problema na execução: $LIFECYCLE"
            exit 1
            ;;
    esac

    sleep 30
done

# =============================================================
# PASSO 5 — RELATÓRIO FINAL
# =============================================================
echo ""
echo "[5/5] Gerando relatório final..."

RUN_INFO_FINAL=$(databricks runs get $PERFIL --run-id $RUN_ID 2>/dev/null)

echo $RUN_INFO_FINAL | python3 -c "
import sys, json
from datetime import datetime

data = json.load(sys.stdin)
state = data.get('state', {})

inicio_ts = data.get('start_time', 0)
fim_ts = data.get('end_time', 0)

if inicio_ts and fim_ts:
    duracao = (fim_ts - inicio_ts) / 1000
    inicio_str = datetime.fromtimestamp(inicio_ts/1000).strftime('%H:%M:%S')
    fim_str = datetime.fromtimestamp(fim_ts/1000).strftime('%H:%M:%S')
    print(f'Início:    {inicio_str}')
    print(f'Término:   {fim_str}')
    print(f'Duração:   {duracao:.0f} segundos ({duracao/60:.1f} minutos)')

print(f'Status:    {state.get(\"result_state\", \"N/A\")}')
" 2>/dev/null

echo ""
echo "============================================="
echo "PIPELINE CONCLUÍDO!"
echo "Run ID: $RUN_ID"
echo "Data: $(date '+%Y-%m-%d %H:%M:%S')"
echo "============================================="
