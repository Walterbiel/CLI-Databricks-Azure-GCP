#!/bin/bash
# =============================================================
# 02_autenticacao.sh
# GCP CLI — Autenticação e Gerenciamento de Identidade
#
# Objetivo: Configurar autenticação no GCP via gcloud,
#           incluindo service accounts para automação.
#
# Formas de autenticação:
#   1. gcloud auth login       → Usuário humano (navegador)
#   2. Service Account Key     → Automação/CI/CD (arquivo JSON)
#   3. Workload Identity       → Dentro do GCP (sem chave)
#   4. Application Default     → Para SDKs Python/Java/etc.
# =============================================================

echo "=== GCP CLI — Autenticação ==="

# =============================================================
# PARTE 1 — LOGIN INTERATIVO (Para uso humano)
# =============================================================

echo ""
echo "=== Login interativo ==="

# -------------------------------------------------------
# Login padrão — abre o navegador para autenticação Google
# Salva o token em ~/.config/gcloud/credentials.db
# -------------------------------------------------------
# gcloud auth login

# -------------------------------------------------------
# Login sem abrir navegador (para servidores sem interface gráfica)
# Gera um link que você abre em outro dispositivo
# -------------------------------------------------------
# gcloud auth login --no-launch-browser

# -------------------------------------------------------
# Login para uso com Application Default Credentials (ADC)
# Necessário para SDKs Python, Java, etc. usarem suas credenciais
# -------------------------------------------------------
# gcloud auth application-default login

# Ver quais contas estão logadas
gcloud auth list 2>/dev/null || echo "Execute gcloud auth login primeiro."

# =============================================================
# PARTE 2 — CONFIGURAR PROJETO
# =============================================================

echo ""
echo "=== Configurando projeto ==="

# -------------------------------------------------------
# Listar projetos disponíveis
# -------------------------------------------------------
# gcloud projects list --format="table(projectId, name, createTime)"

# -------------------------------------------------------
# Definir projeto padrão
# Use o PROJECT_ID (não o nome!) — visível no console GCP
# -------------------------------------------------------
# gcloud config set project MEU-PROJETO-ID

# Verificar projeto atual
PROJETO=$(gcloud config get-value project 2>/dev/null)
echo "Projeto atual: ${PROJETO:-'(não configurado)'}"

# =============================================================
# PARTE 3 — SERVICE ACCOUNT (Para automação e CI/CD)
# =============================================================
# Uma Service Account é uma "conta de serviço" no GCP.
# É a forma correta de autenticar scripts, pipelines e aplicações.
# Funciona com um arquivo de chave JSON.

echo ""
echo "=== Service Accounts ==="

# -------------------------------------------------------
# Criar uma Service Account para pipelines de dados
# -------------------------------------------------------
criar_service_account() {
    local PROJETO=$1
    local SA_NAME="sa-pipeline-dados"
    local SA_EMAIL="${SA_NAME}@${PROJETO}.iam.gserviceaccount.com"

    echo "Criando Service Account: $SA_NAME no projeto $PROJETO"

    # Criar a service account
    gcloud iam service-accounts create $SA_NAME \
      --display-name "Service Account para Pipelines de Dados" \
      --description "Usada pelos pipelines de ETL e jobs de dados" \
      --project $PROJETO

    echo "Service Account criada: $SA_EMAIL"

    # -------------------------------------------------------
    # Conceder permissões necessárias para dados
    # Roles mais comuns para pipeline de dados:
    # -------------------------------------------------------

    # Permissão para ler e escrever em GCS
    gcloud projects add-iam-policy-binding $PROJETO \
      --member="serviceAccount:${SA_EMAIL}" \
      --role="roles/storage.objectAdmin"

    # Permissão para executar queries e editar dados no BigQuery
    gcloud projects add-iam-policy-binding $PROJETO \
      --member="serviceAccount:${SA_EMAIL}" \
      --role="roles/bigquery.dataEditor"

    # Permissão para executar jobs BigQuery (queries)
    gcloud projects add-iam-policy-binding $PROJETO \
      --member="serviceAccount:${SA_EMAIL}" \
      --role="roles/bigquery.jobUser"

    # Permissão para criar e gerenciar jobs Dataflow
    gcloud projects add-iam-policy-binding $PROJETO \
      --member="serviceAccount:${SA_EMAIL}" \
      --role="roles/dataflow.developer"

    # Permissão para criar e gerenciar clusters Dataproc
    gcloud projects add-iam-policy-binding $PROJETO \
      --member="serviceAccount:${SA_EMAIL}" \
      --role="roles/dataproc.editor"

    # -------------------------------------------------------
    # Gerar o arquivo de chave JSON
    # ATENÇÃO: Este arquivo é ALTAMENTE SENSÍVEL!
    # Trate-o como uma senha — nunca versione no Git!
    # -------------------------------------------------------
    gcloud iam service-accounts keys create \
      ./sa-pipeline-dados-key.json \
      --iam-account=$SA_EMAIL \
      --project=$PROJETO

    echo ""
    echo "✓ Chave gerada: ./sa-pipeline-dados-key.json"
    echo "  ATENÇÃO: Guarde este arquivo com segurança!"
    echo "  NUNCA faça commit deste arquivo no Git!"
}

# Descomentar para criar a service account:
# criar_service_account "MEU-PROJETO-ID"

# -------------------------------------------------------
# Autenticar com uma Service Account existente
# -------------------------------------------------------
ativar_service_account() {
    local KEY_FILE=$1

    echo "Ativando autenticação com service account..."

    # Ativa as credenciais do arquivo JSON
    gcloud auth activate-service-account \
      --key-file=$KEY_FILE

    echo "✓ Service account ativada!"
    gcloud auth list
}

# ativar_service_account "./sa-pipeline-dados-key.json"

# -------------------------------------------------------
# Usar variável de ambiente GOOGLE_APPLICATION_CREDENTIALS
# Esta é a forma mais comum em CI/CD e containers
# Os SDKs Python/Java usam esta variável automaticamente
# -------------------------------------------------------
configurar_adc() {
    echo ""
    echo "=== Application Default Credentials (ADC) ==="

    cat << 'EOF'
# Método 1: Apontar para o arquivo de chave
export GOOGLE_APPLICATION_CREDENTIALS="/caminho/para/sa-key.json"

# Método 2: Usar suas credenciais pessoais (para dev local)
gcloud auth application-default login

# Verificar qual credencial está sendo usada pelo SDK
gcloud auth application-default print-access-token

# No GitHub Actions:
# env:
#   GOOGLE_CREDENTIALS: ${{ secrets.GCP_SA_KEY }}  (conteúdo do JSON)
# steps:
#   - uses: google-github-actions/auth@v1
#     with:
#       credentials_json: ${{ secrets.GCP_SA_KEY }}
EOF
}

# =============================================================
# PARTE 4 — GERENCIAR PERMISSÕES (IAM)
# =============================================================

echo ""
echo "=== IAM — Gerenciamento de permissões ==="

# Listar membros e roles de um projeto
# gcloud projects get-iam-policy MEU-PROJETO \
#   --format="table(bindings.role, bindings.members)"

# Adicionar permissão a um usuário
# gcloud projects add-iam-policy-binding MEU-PROJETO \
#   --member="user:analista@empresa.com" \
#   --role="roles/bigquery.dataViewer"

# Adicionar permissão a um grupo
# gcloud projects add-iam-policy-binding MEU-PROJETO \
#   --member="group:time-dados@empresa.com" \
#   --role="roles/bigquery.dataEditor"

# Remover permissão
# gcloud projects remove-iam-policy-binding MEU-PROJETO \
#   --member="user:usuario@empresa.com" \
#   --role="roles/bigquery.dataViewer"

# Roles mais usadas em dados
cat << 'ROLES'
=== ROLES COMUNS PARA DADOS ===

GCS (Storage):
  roles/storage.objectViewer     → Leitura de arquivos
  roles/storage.objectCreator    → Criação de arquivos (sem leitura)
  roles/storage.objectAdmin      → Leitura + escrita + delete
  roles/storage.admin            → Admin completo de buckets

BigQuery:
  roles/bigquery.dataViewer      → Leitura de dados das tabelas
  roles/bigquery.dataEditor      → Leitura + escrita nas tabelas
  roles/bigquery.dataOwner       → Admin das tabelas/datasets
  roles/bigquery.jobUser         → Executar queries/jobs
  roles/bigquery.user            → DataViewer + jobUser (combo comum)
  roles/bigquery.admin           → Admin completo

Dataflow:
  roles/dataflow.developer       → Criar e gerenciar jobs
  roles/dataflow.viewer          → Visualizar jobs

Dataproc:
  roles/dataproc.editor          → Criar e gerenciar clusters/jobs
  roles/dataproc.viewer          → Visualizar clusters/jobs
ROLES

# =============================================================
# PARTE 5 — VERIFICAR STATUS DA AUTENTICAÇÃO
# =============================================================

echo ""
echo "=== Status da autenticação ==="

# Ver conta ativa
echo "Conta ativa:"
gcloud auth list --filter=status:ACTIVE --format="value(account)" 2>/dev/null

# Ver token de acesso atual (útil para testar APIs)
# gcloud auth print-access-token

# Ver configurações completas
echo ""
echo "Configuração atual:"
gcloud config list 2>/dev/null

echo ""
echo "========================================="
echo "Autenticação configurada!"
echo "Próximo passo: execute 03_gcs_storage.sh"
echo "========================================="
