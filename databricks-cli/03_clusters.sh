#!/bin/bash
# =============================================================
# 03_clusters.sh
# Databricks CLI — Criação e Gerenciamento de Clusters
#
# Objetivo: Criar, listar, iniciar, parar e configurar clusters
#           Spark no Databricks via CLI.
#
# Tipos de cluster:
#   - All-Purpose: Para notebooks interativos e exploração
#   - Job Cluster: Criado e destruído automaticamente por jobs
#                  (mais barato — ideal para produção)
# =============================================================

# =============================================================
# VARIÁVEIS DE CONFIGURAÇÃO
# =============================================================

# Perfil a usar (deixe vazio para usar o DEFAULT)
PERFIL=""   # Exemplo: "--profile producao"
# PERFIL="--profile dev"

echo "=== Databricks CLI — Clusters ==="

# =============================================================
# PARTE 1 — LISTAR CLUSTERS
# =============================================================

echo ""
echo "=== Listando clusters ==="

# Listar todos os clusters do workspace
# O --output JSON retorna o JSON completo com todos os detalhes
databricks clusters list $PERFIL --output JSON 2>/dev/null | \
  python3 -c "
import sys, json

data = json.load(sys.stdin)
clusters = data.get('clusters', [])

if not clusters:
    print('Nenhum cluster encontrado.')
else:
    print(f'Total de clusters: {len(clusters)}')
    print()
    print(f'{'Nome':<40} {'ID':<25} {'Estado':<15} {'Versão Spark':<20}')
    print('-' * 100)
    for c in clusters:
        nome = c.get('cluster_name', 'N/A')[:38]
        cid = c.get('cluster_id', 'N/A')[:23]
        estado = c.get('state', 'N/A')
        versao = c.get('spark_version', 'N/A')[:18]
        print(f'{nome:<40} {cid:<25} {estado:<15} {versao:<20}')
" 2>/dev/null || echo "Falha ao listar clusters. Verifique a autenticação."

# =============================================================
# PARTE 2 — CRIAR CLUSTER (All-Purpose)
# =============================================================

echo ""
echo "=== Criando cluster All-Purpose ==="

# -------------------------------------------------------
# Versões Spark disponíveis — use 'databricks clusters spark-versions'
# Exemplos de versões comuns:
#   13.3.x-scala2.12   → LTS (Long Term Support) — recomendado para produção
#   14.3.x-scala2.12   → Mais recente
#   13.3.x-cpu-ml-scala2.12 → Com bibliotecas de Machine Learning
#
# Tipos de nó (Azure) — exemplos:
#   Standard_DS3_v2    → 4 vCores, 14GB RAM (dev/test)
#   Standard_DS4_v2    → 8 vCores, 28GB RAM (produção)
#   Standard_E8ds_v4   → 8 vCores, 64GB RAM (analytics pesado)
# -------------------------------------------------------

# Criar cluster básico para desenvolvimento
CLUSTER_ID=$(databricks clusters create $PERFIL --json '{
  "cluster_name": "cluster-dev-dados",
  "spark_version": "13.3.x-scala2.12",
  "node_type_id": "Standard_DS3_v2",
  "num_workers": 2,
  "autotermination_minutes": 30,
  "spark_conf": {
    "spark.sql.extensions": "io.delta.sql.DeltaSparkSessionExtension",
    "spark.sql.catalog.spark_catalog": "org.apache.spark.sql.delta.catalog.DeltaCatalog"
  },
  "spark_env_vars": {
    "PYSPARK_PYTHON": "/databricks/python3/bin/python3"
  }
}' 2>/dev/null | python3 -c "import sys,json; print(json.load(sys.stdin).get('cluster_id',''))" 2>/dev/null)

echo "Cluster criado! ID: $CLUSTER_ID"

# -------------------------------------------------------
# Criar cluster com auto-scaling
# Auto-scaling ajusta o número de workers automaticamente
# baseado na carga de trabalho — ótimo para custos variáveis
# -------------------------------------------------------
# databricks clusters create $PERFIL --json '{
#   "cluster_name": "cluster-autoscale-etl",
#   "spark_version": "13.3.x-scala2.12",
#   "node_type_id": "Standard_DS3_v2",
#   "autoscale": {
#     "min_workers": 1,
#     "max_workers": 8
#   },
#   "autotermination_minutes": 60
# }'

# -------------------------------------------------------
# Criar cluster com bibliotecas pré-instaladas
# -------------------------------------------------------
# databricks clusters create $PERFIL --json '{
#   "cluster_name": "cluster-ml-producao",
#   "spark_version": "13.3.x-cpu-ml-scala2.12",
#   "node_type_id": "Standard_DS4_v2",
#   "num_workers": 4,
#   "autotermination_minutes": 60,
#   "libraries": [
#     {"pypi": {"package": "pandas==2.1.0"}},
#     {"pypi": {"package": "scikit-learn==1.3.0"}},
#     {"pypi": {"package": "mlflow==2.8.0"}},
#     {"maven": {"coordinates": "com.databricks:spark-xml_2.12:0.16.0"}}
#   ]
# }'

# =============================================================
# PARTE 3 — GERENCIAR ESTADO DO CLUSTER
# =============================================================

echo ""
echo "=== Gerenciando estado dos clusters ==="

# Ver informações detalhadas de um cluster
if [ -n "$CLUSTER_ID" ]; then
    echo "Detalhes do cluster $CLUSTER_ID:"
    databricks clusters get $PERFIL --cluster-id $CLUSTER_ID 2>/dev/null | \
      python3 -c "
import sys, json
c = json.load(sys.stdin)
print(f'  Nome:        {c.get(\"cluster_name\")}')
print(f'  Estado:      {c.get(\"state\")}')
print(f'  Versão Spark:{c.get(\"spark_version\")}')
print(f'  Workers:     {c.get(\"num_workers\")}')
print(f'  Nó:          {c.get(\"node_type_id\")}')
" 2>/dev/null
fi

# -------------------------------------------------------
# Iniciar um cluster que está parado
# Um cluster pode estar: RUNNING, TERMINATED, PENDING, RESTARTING
# -------------------------------------------------------
# databricks clusters start $PERFIL --cluster-id $CLUSTER_ID

# Parar (terminar) um cluster
# IMPORTANTE: Salva $ quando cluster não está em uso
# databricks clusters delete $PERFIL --cluster-id $CLUSTER_ID

# Reiniciar um cluster
# databricks clusters restart $PERFIL --cluster-id $CLUSTER_ID

# Editar configurações de um cluster existente
# databricks clusters edit $PERFIL --json '{
#   "cluster_id": "SEU-CLUSTER-ID",
#   "cluster_name": "cluster-dev-dados",
#   "spark_version": "13.3.x-scala2.12",
#   "node_type_id": "Standard_DS3_v2",
#   "num_workers": 4,
#   "autotermination_minutes": 60
# }'

# =============================================================
# PARTE 4 — LISTAR VERSÕES E TIPOS DE NÓ DISPONÍVEIS
# =============================================================

echo ""
echo "=== Versões Spark disponíveis ==="

# Listar versões disponíveis de Spark (filtrando as mais recentes)
databricks clusters spark-versions $PERFIL 2>/dev/null | \
  python3 -c "
import sys, json
data = json.load(sys.stdin)
versoes = data.get('versions', [])
# Filtra apenas versões estáveis (não beta/RC)
versoes_ltm = [v for v in versoes if 'x-scala' in v.get('key', '') and 'ml' not in v.get('key', '')]
print(f'Versões estáveis disponíveis (primeiras 10):')
for v in versoes_ltm[:10]:
    print(f'  {v[\"key\"]:<40} → {v[\"name\"]}')
" 2>/dev/null || echo "Execute com autenticação configurada."

# Listar tipos de nó disponíveis (VMs)
# databricks clusters list-node-types $PERFIL | \
#   python3 -c "
# import sys, json
# data = json.load(sys.stdin)
# nos = data.get('node_types', [])
# nos_ordenados = sorted(nos, key=lambda x: x.get('memory_mb', 0))
# print('Tipos de nó disponíveis:')
# for n in nos_ordenados[:10]:
#     print(f'  {n[\"node_type_id\"]:<30} {n[\"num_cores\"]} cores, {n[\"memory_mb\"]//1024}GB RAM')
# "

# =============================================================
# PARTE 5 — INSTALAR BIBLIOTECAS EM CLUSTER EXISTENTE
# =============================================================

echo ""
echo "=== Instalando bibliotecas em cluster ==="

# -------------------------------------------------------
# Instalar biblioteca Python (PyPI)
# -------------------------------------------------------
# databricks libraries install $PERFIL \
#   --cluster-id $CLUSTER_ID \
#   --pypi-package "pandas==2.1.0"

# -------------------------------------------------------
# Instalar múltiplas bibliotecas de uma vez (via JSON)
# -------------------------------------------------------
# databricks libraries install $PERFIL \
#   --cluster-id $CLUSTER_ID \
#   --json '[
#     {"pypi": {"package": "pandas==2.1.0"}},
#     {"pypi": {"package": "sqlalchemy==2.0.0"}},
#     {"pypi": {"package": "pyarrow==14.0.0"}}
#   ]'

# -------------------------------------------------------
# Instalar biblioteca Maven (JVM/Java)
# -------------------------------------------------------
# databricks libraries install $PERFIL \
#   --cluster-id $CLUSTER_ID \
#   --maven-coordinates "com.databricks:spark-xml_2.12:0.16.0"

# Ver bibliotecas instaladas em um cluster
# databricks libraries cluster-status $PERFIL --cluster-id $CLUSTER_ID

# =============================================================
# PARTE 6 — BOAS PRÁTICAS COM CLUSTERS
# =============================================================

echo ""
echo "=== Boas práticas com clusters ==="

cat << 'EOF'
RECOMENDAÇÕES:

1. DESENVOLVIMENTO (notebooks interativos):
   - Use All-Purpose Cluster com autotermination de 30-60 min
   - 2-4 workers é suficiente para exploração
   - node_type_id: Standard_DS3_v2 (boa relação custo/benefício)

2. PRODUÇÃO (jobs agendados):
   - Use Job Cluster (criado e destruído pelo job)
   - Economiza até 70% comparado a all-purpose cluster
   - Configure no JSON do job: "new_cluster": { ... }

3. MACHINE LEARNING:
   - Use versões com sufixo '-ml': 13.3.x-cpu-ml-scala2.12
   - Já vêm com scikit-learn, MLflow, TensorFlow pré-instalados

4. AUTO-SCALING vs WORKERS FIXOS:
   - Auto-scaling: ideal para cargas variáveis (bom custo-benefício)
   - Workers fixos: ideal para tempo de execução previsível

5. AUTOTERMINATION:
   - SEMPRE configure para dev clusters
   - 30 min é um bom valor padrão
   - Economiza dinheiro quando você esquece o cluster ligado

6. VERSÃO SPARK:
   - Use versões LTS para produção (mais estáveis)
   - 13.3.x é LTS atualmente — preferido para produção
EOF

echo ""
echo "========================================="
echo "Script de clusters concluído!"
echo "Próximo passo: execute 04_jobs.sh"
echo "========================================="
