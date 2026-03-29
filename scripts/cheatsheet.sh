#!/bin/bash
# =============================================================
# scripts/cheatsheet.sh
# Comandos mais usados no dia a dia — referência rápida
#
# Não é para executar diretamente — é para copiar e colar.
# Execute: cat scripts/cheatsheet.sh | less
# =============================================================

cat << 'CHEATSHEET'
╔══════════════════════════════════════════════════════════════════╗
║           CHEATSHEET — CLI Azure, Databricks e GCP              ║
║              Comandos mais usados por engenheiros de dados       ║
╚══════════════════════════════════════════════════════════════════╝

══════════════════════════════════════════
  AZURE CLI (az)
══════════════════════════════════════════

AUTENTICAÇÃO:
  az login                                      # Login interativo
  az login --service-principal -u APP_ID -p SECRET --tenant TENANT_ID
  az account list --output table                # Ver subscriptions
  az account set --subscription "NOME-OU-ID"   # Mudar subscription

CONFIGURAÇÃO:
  az configure --defaults group=MEU-RG location=brazilsouth
  az configure --list-defaults                  # Ver configurações

STORAGE:
  az storage account create --name CONTA --resource-group RG --location brazilsouth --sku Standard_LRS
  az storage container create --name CONTAINER --account-name CONTA
  az storage blob upload --account-name CONTA --container-name CTR --file ARQUIVO --name DESTINO
  az storage blob upload-batch --source PASTA --destination CTR --account-name CONTA
  az storage blob list --account-name CONTA --container-name CTR --output table
  az storage blob download --account-name CONTA --container-name CTR --name BLOB --file LOCAL
  az storage account keys list --account-name CONTA --query "[0].value" --output tsv

DATA FACTORY:
  az datafactory create --factory-name ADF --resource-group RG --location brazilsouth
  az datafactory pipeline list --factory-name ADF --resource-group RG
  az datafactory pipeline create-run --factory-name ADF --resource-group RG --pipeline-name NOME
  az datafactory pipeline-run show --factory-name ADF --resource-group RG --run-id ID

AZURE SQL:
  az sql server create --name SERVIDOR --resource-group RG --location brazilsouth --admin-user USER --admin-password PASS
  az sql db create --resource-group RG --server SERVIDOR --name BANCO --service-objective S1
  az sql db list --server SERVIDOR --resource-group RG --output table

SYNAPSE:
  az synapse workspace create --name WS --resource-group RG --storage-account STORAGE --file-system FS --sql-admin-login-user USER --sql-admin-login-password PASS --location brazilsouth
  az synapse sql pool list --workspace-name WS --resource-group RG
  az synapse sql pool pause --workspace-name WS --resource-group RG --name POOL  # ECONOMIZE $$$
  az synapse sql pool resume --workspace-name WS --resource-group RG --name POOL

DICAS AZURE:
  az COMANDO --output table      # Saída visual
  az COMANDO --output json       # Saída JSON para scripts
  az COMANDO --output tsv        # Saída TSV para pipes
  az COMANDO --query "[].name"   # Filtrar com JMESPath

══════════════════════════════════════════
  DATABRICKS CLI
══════════════════════════════════════════

AUTENTICAÇÃO:
  databricks configure --token                  # Configurar interativamente
  databricks configure --token --profile PERFIL # Para múltiplos workspaces
  cat ~/.databrickscfg                          # Ver configurações

CLUSTERS:
  databricks clusters list                      # Listar clusters
  databricks clusters get --cluster-id ID       # Ver detalhes
  databricks clusters create --json '{...}'     # Criar cluster
  databricks clusters start --cluster-id ID     # Iniciar cluster
  databricks clusters delete --cluster-id ID    # Parar cluster (economize $)
  databricks clusters spark-versions            # Versões disponíveis

JOBS:
  databricks jobs list                          # Listar jobs
  databricks jobs get --job-id ID               # Ver detalhes
  databricks jobs create --json '{...}'         # Criar job
  databricks jobs run-now --job-id ID           # Executar agora
  databricks jobs run-now --job-id ID --notebook-params '{"k":"v"}'  # Com parâmetros
  databricks runs get --run-id ID               # Ver status de execução
  databricks runs cancel --run-id ID            # Cancelar execução
  databricks runs list --job-id ID              # Histórico de execuções

DBFS (File System):
  databricks fs ls dbfs:/                       # Listar raiz
  databricks fs ls dbfs:/FileStore/             # Listar FileStore
  databricks fs mkdirs dbfs:/pasta/             # Criar diretório
  databricks fs cp arquivo.py dbfs:/FileStore/  # Upload
  databricks fs cp --recursive pasta/ dbfs:/FileStore/pasta/  # Upload recursivo
  databricks fs cp dbfs:/FileStore/arquivo.csv ./  # Download
  databricks fs rm dbfs:/FileStore/arquivo.csv  # Deletar arquivo
  databricks fs rm --recursive dbfs:/pasta/     # Deletar pasta

SECRETS:
  databricks secrets list-scopes                # Listar scopes
  databricks secrets create-scope --scope NOME  # Criar scope
  databricks secrets put --scope SCOPE --key KEY  # Adicionar segredo (interativo)
  databricks secrets put --scope SCOPE --key KEY --string-value VALOR  # Via string
  databricks secrets list --scope SCOPE         # Listar keys (nunca os valores!)
  databricks secrets delete --scope SCOPE --key KEY  # Deletar segredo

REPOS:
  databricks repos list                         # Listar repos
  databricks repos create --url URL --provider gitHub  # Clonar repo
  databricks repos update --repo-id ID --branch main   # Atualizar (git pull)
  databricks repos get --repo-id ID             # Ver detalhes

DICAS DATABRICKS:
  --profile NOME     # Usar perfil específico em qualquer comando
  --output JSON      # Saída JSON para scripts Python
  databricks GRUPO help  # Ver ajuda de qualquer grupo de comandos

══════════════════════════════════════════
  GCP CLI (gcloud + gsutil + bq)
══════════════════════════════════════════

AUTENTICAÇÃO:
  gcloud auth login                              # Login interativo
  gcloud auth activate-service-account --key-file=KEY.json  # Service Account
  gcloud auth list                               # Ver contas logadas
  gcloud config set project PROJETO-ID           # Definir projeto
  gcloud config list                             # Ver configurações

GCS (gsutil):
  gsutil mb -p PROJETO -l southamerica-east1 gs://bucket/  # Criar bucket
  gsutil ls gs://bucket/                         # Listar bucket
  gsutil ls -l gs://bucket/pasta/                # Listar com detalhes
  gsutil cp arquivo.csv gs://bucket/pasta/       # Upload
  gsutil -m cp -r pasta/ gs://bucket/destino/    # Upload recursivo paralelo
  gsutil cp gs://bucket/arquivo.csv ./           # Download
  gsutil -m rsync -r ./local/ gs://bucket/       # Sincronizar
  gsutil rm gs://bucket/arquivo.csv              # Deletar
  gsutil -m rm -r gs://bucket/pasta/             # Deletar pasta

BIGQUERY (bq):
  bq ls                                          # Listar datasets
  bq ls PROJETO:DATASET                          # Listar tabelas
  bq show PROJETO:DATASET.TABELA                 # Ver schema/detalhes
  bq mk --dataset --location=southamerica-east1 PROJETO:DATASET  # Criar dataset
  bq mk --table PROJETO:DATASET.TABELA "campo:TIPO,campo2:TIPO"  # Criar tabela
  bq load --source_format=CSV --skip_leading_rows=1 --autodetect PROJETO:DS.TAB gs://bucket/*.csv
  bq load --source_format=PARQUET PROJETO:DS.TAB gs://bucket/*.parquet
  bq query --use_legacy_sql=false "SELECT * FROM PROJETO.DS.TAB LIMIT 10"
  bq query --use_legacy_sql=false --destination_table="PROJETO:DS.NOVA_TAB" "SELECT ..."
  bq extract PROJETO:DS.TAB gs://bucket/export_*.csv  # Exportar
  bq rm -f PROJETO:DS.TABELA                     # Deletar tabela
  bq rm -r -f PROJETO:DS                         # Deletar dataset

DATAFLOW:
  gcloud dataflow jobs list --region southamerica-east1
  gcloud dataflow jobs run NOME --gcs-location TEMPLATE --region REGIAO --parameters k=v
  gcloud dataflow jobs describe JOB-ID --region REGIAO
  gcloud dataflow jobs cancel JOB-ID --region REGIAO

DATAPROC:
  gcloud dataproc clusters list --region southamerica-east1
  gcloud dataproc clusters create NOME --region REGIAO --num-workers 2 --worker-machine-type n1-standard-4
  gcloud dataproc jobs submit pyspark SCRIPT.py --cluster CLUSTER --region REGIAO
  gcloud dataproc jobs list --cluster CLUSTER --region REGIAO
  gcloud dataproc clusters delete NOME --region REGIAO --quiet  # ECONOMIZE $$$

DICAS GCP:
  --format="table(campo1, campo2)"   # Formatar saída como tabela
  --format="value(campo)"            # Retornar apenas um campo
  --format="json"                    # JSON para scripts
  --filter="status=RUNNING"          # Filtrar resultados
  --project=PROJETO                  # Especificar projeto
  --region=southamerica-east1        # Especificar região (Brasil)

══════════════════════════════════════════
  BOAS PRÁTICAS GERAIS
══════════════════════════════════════════

SEGURANÇA:
  # Nunca coloque credenciais em scripts!
  export DATABRICKS_TOKEN="dapi_..."        # Use variáveis de ambiente
  export GOOGLE_APPLICATION_CREDENTIALS="./sa.json"
  export AZURE_CLIENT_SECRET="..."

AUTOMAÇÃO:
  # Use saída TSV/value para capturar IDs em scripts
  CLUSTER_ID=$(databricks clusters list --output JSON | python3 -c "...")
  ACCOUNT_KEY=$(az storage account keys list --query "[0].value" --output tsv)
  SA_EMAIL=$(gcloud iam service-accounts list --format="value(email)" --filter="name:sa-dados")

CUSTO:
  # Azure: Pause SQL Pools quando não usar!
  az synapse sql pool pause --workspace-name WS --resource-group RG --name POOL

  # GCP: Delete clusters Dataproc após uso!
  gcloud dataproc clusters delete CLUSTER --region REGIAO --quiet

  # Databricks: Configure autotermination nos clusters!
  "autotermination_minutes": 30

CHEATSHEET

echo ""
echo "Para ver este cheatsheet a qualquer momento:"
echo "  bash scripts/cheatsheet.sh"
echo "  cat scripts/cheatsheet.sh | less"
