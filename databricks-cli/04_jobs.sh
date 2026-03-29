#!/bin/bash
# =============================================================
# 04_jobs.sh
# Databricks CLI — Criação e Execução de Jobs
#
# Objetivo: Automatizar execução de notebooks e scripts Python
#           no Databricks via Jobs.
#
# O que é um Job no Databricks?
#   Um Job é uma tarefa agendada ou disparada manualmente que
#   executa um notebook, script Python, JAR ou pipeline DLT
#   em um cluster Databricks.
#
# Tipos de task:
#   - notebook_task: Executa um notebook do workspace
#   - spark_python_task: Executa um script .py no DBFS
#   - spark_jar_task: Executa um JAR Java/Scala
#   - pipeline_task: Executa um pipeline Delta Live Tables
#   - python_wheel_task: Executa uma Python wheel package
# =============================================================

PERFIL=""   # Exemplo: "--profile producao"

echo "=== Databricks CLI — Jobs ==="

# =============================================================
# PARTE 1 — LISTAR JOBS
# =============================================================

echo ""
echo "=== Listando jobs ==="

databricks jobs list $PERFIL 2>/dev/null | \
  python3 -c "
import sys, json
data = json.load(sys.stdin)
jobs = data.get('jobs', [])
if not jobs:
    print('Nenhum job encontrado.')
else:
    print(f'Total de jobs: {len(jobs)}')
    print()
    print(f'{'ID':<10} {'Nome':<50} {'Criado em':<25}')
    print('-' * 85)
    from datetime import datetime
    for j in jobs:
        jid = str(j.get('job_id',''))
        nome = j.get('settings',{}).get('name','N/A')[:48]
        ts = j.get('created_time', 0)
        criado = datetime.fromtimestamp(ts/1000).strftime('%Y-%m-%d %H:%M') if ts else 'N/A'
        print(f'{jid:<10} {nome:<50} {criado:<25}')
" 2>/dev/null || echo "Execute com autenticação configurada."

# =============================================================
# PARTE 2 — CRIAR JOB QUE EXECUTA UM NOTEBOOK
# =============================================================

echo ""
echo "=== Criando job de notebook ==="

# -------------------------------------------------------
# Job simples: executa um notebook em um job cluster
# O job cluster é criado especificamente para este job e
# destruído ao final — MUITO mais barato que all-purpose cluster
# -------------------------------------------------------
JOB_ID=$(databricks jobs create $PERFIL --json '{
  "name": "job-processamento-vendas",
  "tasks": [
    {
      "task_key": "processar-vendas",
      "description": "Processa os dados de vendas diários",
      "notebook_task": {
        "notebook_path": "/Repos/meu-usuario/meu-projeto/notebooks/processar_vendas",
        "base_parameters": {
          "data_inicio": "2024-01-01",
          "data_fim": "2024-01-31",
          "ambiente": "producao"
        }
      },
      "new_cluster": {
        "spark_version": "13.3.x-scala2.12",
        "node_type_id": "Standard_DS3_v2",
        "num_workers": 2,
        "spark_conf": {
          "spark.sql.extensions": "io.delta.sql.DeltaSparkSessionExtension"
        }
      },
      "timeout_seconds": 3600,
      "max_retries": 1,
      "min_retry_interval_millis": 300000
    }
  ],
  "email_notifications": {
    "on_failure": ["meu-email@empresa.com"]
  }
}' 2>/dev/null | python3 -c "import sys,json; print(json.load(sys.stdin).get('job_id',''))" 2>/dev/null)

echo "Job criado! ID: $JOB_ID"

# =============================================================
# PARTE 3 — CRIAR JOB COM MÚLTIPLAS TASKS (Pipeline)
# =============================================================

echo ""
echo "=== Criando job multi-task (pipeline) ==="

# -------------------------------------------------------
# Job com múltiplas tasks dependentes entre si
# Isso forma um DAG (Directed Acyclic Graph) de execução
# Similar a um pipeline Airflow, mas dentro do Databricks
# -------------------------------------------------------
databricks jobs create $PERFIL --json '{
  "name": "pipeline-dados-completo",
  "tasks": [
    {
      "task_key": "ingestao",
      "description": "Ingere dados brutos para a camada Raw",
      "notebook_task": {
        "notebook_path": "/Repos/projeto/notebooks/01_ingestao"
      },
      "new_cluster": {
        "spark_version": "13.3.x-scala2.12",
        "node_type_id": "Standard_DS3_v2",
        "num_workers": 2
      }
    },
    {
      "task_key": "transformacao",
      "description": "Transforma dados Raw para Silver",
      "depends_on": [{"task_key": "ingestao"}],
      "notebook_task": {
        "notebook_path": "/Repos/projeto/notebooks/02_transformacao"
      },
      "new_cluster": {
        "spark_version": "13.3.x-scala2.12",
        "node_type_id": "Standard_DS4_v2",
        "num_workers": 4
      }
    },
    {
      "task_key": "agregacao",
      "description": "Agrega dados Silver para Gold",
      "depends_on": [{"task_key": "transformacao"}],
      "notebook_task": {
        "notebook_path": "/Repos/projeto/notebooks/03_agregacao"
      },
      "new_cluster": {
        "spark_version": "13.3.x-scala2.12",
        "node_type_id": "Standard_DS3_v2",
        "num_workers": 2
      }
    }
  ],
  "schedule": {
    "quartz_cron_expression": "0 0 2 * * ?",
    "timezone_id": "America/Sao_Paulo",
    "pause_status": "UNPAUSED"
  }
}' 2>/dev/null

echo "Job multi-task criado!"

# =============================================================
# PARTE 4 — EXECUTAR JOBS
# =============================================================

echo ""
echo "=== Executando jobs ==="

# -------------------------------------------------------
# Executar um job manualmente (disparar agora)
# -------------------------------------------------------
if [ -n "$JOB_ID" ]; then
    echo "Executando job $JOB_ID..."
    RUN_ID=$(databricks jobs run-now $PERFIL --job-id $JOB_ID 2>/dev/null | \
      python3 -c "import sys,json; print(json.load(sys.stdin).get('run_id',''))" 2>/dev/null)
    echo "Execução iniciada! Run ID: $RUN_ID"
fi

# -------------------------------------------------------
# Executar com parâmetros sobrescritos (override de parâmetros)
# -------------------------------------------------------
# databricks jobs run-now $PERFIL \
#   --job-id $JOB_ID \
#   --notebook-params '{"data_inicio": "2024-06-01", "data_fim": "2024-06-30"}'

# =============================================================
# PARTE 5 — MONITORAR EXECUÇÕES (RUNS)
# =============================================================

echo ""
echo "=== Monitorando execuções ==="

# Listar todas as execuções recentes
# databricks runs list $PERFIL --limit 10

# Ver detalhes de uma execução específica
monitorar_run() {
    local run_id=$1

    echo "Monitorando run: $run_id"

    while true; do
        RUN_INFO=$(databricks runs get $PERFIL --run-id $run_id 2>/dev/null)

        STATUS=$(echo $RUN_INFO | python3 -c "
import sys, json
data = json.load(sys.stdin)
life = data.get('state', {}).get('life_cycle_state', 'UNKNOWN')
result = data.get('state', {}).get('result_state', '')
print(f'{life}|{result}')
" 2>/dev/null)

        LIFECYCLE=$(echo $STATUS | cut -d'|' -f1)
        RESULT=$(echo $STATUS | cut -d'|' -f2)

        echo "  [$(date '+%H:%M:%S')] Status: $LIFECYCLE"

        case $LIFECYCLE in
            "TERMINATED")
                if [ "$RESULT" = "SUCCESS" ]; then
                    echo "✓ Job finalizado com SUCESSO!"
                else
                    echo "✗ Job FALHOU! Result: $RESULT"
                    # Ver a mensagem de erro
                    echo $RUN_INFO | python3 -c "
import sys, json
data = json.load(sys.stdin)
state = data.get('state', {})
print('Erro:', state.get('state_message', 'Sem mensagem'))
" 2>/dev/null
                fi
                return
                ;;
            "SKIPPED"|"INTERNAL_ERROR")
                echo "✗ Run encerrado com problema: $LIFECYCLE"
                return
                ;;
        esac

        sleep 15   # Verifica a cada 15 segundos
    done
}

# Cancelar uma execução em andamento
# databricks runs cancel $PERFIL --run-id $RUN_ID

# =============================================================
# PARTE 6 — AGENDAMENTO (SCHEDULE)
# =============================================================

echo ""
echo "=== Configurando agendamento ==="

# -------------------------------------------------------
# O agendamento usa formato Cron do Quartz
# Diferença do cron Linux: tem 6 campos (segundos, minutos, horas, dia, mês, dia-da-semana)
#
# Exemplos:
# "0 0 2 * * ?"     → Todo dia às 02:00
# "0 0 */6 * * ?"   → A cada 6 horas
# "0 0 8 ? * MON-FRI" → Dias úteis às 08:00
# "0 30 23 L * ?"   → Último dia do mês às 23:30
# -------------------------------------------------------

# Atualizar o agendamento de um job existente
# databricks jobs update $PERFIL --job-id $JOB_ID --json '{
#   "new_settings": {
#     "schedule": {
#       "quartz_cron_expression": "0 0 2 * * ?",
#       "timezone_id": "America/Sao_Paulo",
#       "pause_status": "UNPAUSED"
#     }
#   }
# }'

# Pausar o agendamento (sem deletar o job)
# databricks jobs update $PERFIL --job-id $JOB_ID --json '{
#   "new_settings": {
#     "schedule": {
#       "quartz_cron_expression": "0 0 2 * * ?",
#       "timezone_id": "America/Sao_Paulo",
#       "pause_status": "PAUSED"
#     }
#   }
# }'

# =============================================================
# PARTE 7 — GERENCIAR JOBS
# =============================================================

echo ""
echo "=== Gerenciando jobs ==="

# Deletar um job
# databricks jobs delete $PERFIL --job-id $JOB_ID

# Ver detalhes completos de um job
# databricks jobs get $PERFIL --job-id $JOB_ID

# Listar execuções de um job específico
# databricks runs list $PERFIL --job-id $JOB_ID --output JSON

echo ""
echo "========================================="
echo "Script de jobs concluído!"
echo "Próximo passo: execute 05_dbfs.sh"
echo "========================================="
