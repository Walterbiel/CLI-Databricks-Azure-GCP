#!/bin/bash
# =============================================================
# 06_secrets.sh
# Databricks CLI — Gerenciamento de Secrets (Segredos)
#
# Objetivo: Criar e gerenciar segredos criptografados no
#           Databricks para uso seguro em notebooks e jobs.
#
# Por que usar Secrets?
#   Nunca salve senhas, tokens ou chaves diretamente no código!
#   O sistema de Secrets do Databricks criptografa os valores
#   e permite acesso controlado nos notebooks via dbutils.
#
# Estrutura:
#   Scope (grupo de segredos)
#   └── Key = Value (criptografado)
#
# Exemplo:
#   Scope: "producao"
#   Key: "db-password" → Value: "MinhaSenh@123" (criptografado)
#   Key: "api-token"   → Value: "Bearer abc123" (criptografado)
# =============================================================

PERFIL=""

echo "=== Databricks CLI — Secrets ==="

# =============================================================
# PARTE 1 — LISTAR SCOPES EXISTENTES
# =============================================================

echo ""
echo "=== Scopes de segredos ==="

databricks secrets list-scopes $PERFIL 2>/dev/null | \
  python3 -c "
import sys, json
data = json.load(sys.stdin)
scopes = data.get('scopes', [])
if not scopes:
    print('Nenhum scope encontrado. Vamos criar um!')
else:
    print(f'Scopes encontrados: {len(scopes)}')
    for s in scopes:
        backend = s.get('backend_type', 'N/A')
        nome = s.get('name', 'N/A')
        print(f'  - {nome} (backend: {backend})')
" 2>/dev/null || echo "Configure a autenticação primeiro."

# =============================================================
# PARTE 2 — CRIAR SCOPES DE SEGREDOS
# =============================================================

echo ""
echo "=== Criando scopes ==="

# -------------------------------------------------------
# Criar scope com backend DATABRICKS (gerenciado pelo Databricks)
# Este é o mais simples — Databricks gerencia a criptografia
# -------------------------------------------------------
databricks secrets create-scope $PERFIL \
  --scope "banco-dados" \
  --initial-manage-principal "users" 2>/dev/null && \
  echo "Scope 'banco-dados' criado!" || \
  echo "Scope 'banco-dados' já existe ou erro na criação."

databricks secrets create-scope $PERFIL \
  --scope "apis-externas" \
  --initial-manage-principal "users" 2>/dev/null && \
  echo "Scope 'apis-externas' criado!"

databricks secrets create-scope $PERFIL \
  --scope "azure-resources" \
  --initial-manage-principal "users" 2>/dev/null && \
  echo "Scope 'azure-resources' criado!"

# -------------------------------------------------------
# Criar scope com backend Azure Key Vault
# Para empresas que já usam o Azure Key Vault para gerenciar segredos
# O Databricks lê diretamente do Key Vault — mais seguro para produção
# -------------------------------------------------------
# databricks secrets create-scope $PERFIL \
#   --scope "keyvault-producao" \
#   --scope-backend-type AZURE_KEYVAULT \
#   --resource-id "/subscriptions/{sub-id}/resourceGroups/{rg}/providers/Microsoft.KeyVault/vaults/{vault-name}" \
#   --dns-name "https://meu-keyvault.vault.azure.net/"

# =============================================================
# PARTE 3 — ADICIONAR SEGREDOS
# =============================================================

echo ""
echo "=== Adicionando segredos ==="

# -------------------------------------------------------
# Método interativo — solicita o valor pelo prompt
# RECOMENDADO: o valor não fica no histórico do terminal
# -------------------------------------------------------
# databricks secrets put $PERFIL \
#   --scope "banco-dados" \
#   --key "senha-postgres"

# -------------------------------------------------------
# Método por string — CUIDADO: fica no histórico do bash!
# Use apenas para desenvolvimento local ou CI/CD com variáveis seguras
# -------------------------------------------------------

# Adicionar segredo de banco de dados
databricks secrets put $PERFIL \
  --scope "banco-dados" \
  --key "host-postgres" \
  --string-value "meu-servidor.postgres.database.azure.com" 2>/dev/null && \
  echo "Segredo 'host-postgres' adicionado!"

databricks secrets put $PERFIL \
  --scope "banco-dados" \
  --key "usuario-postgres" \
  --string-value "admin-dados" 2>/dev/null && \
  echo "Segredo 'usuario-postgres' adicionado!"

# Senha do banco — em produção, USE VARIÁVEL DE AMBIENTE
databricks secrets put $PERFIL \
  --scope "banco-dados" \
  --key "senha-postgres" \
  --string-value "${DB_PASSWORD:-senha-de-exemplo}" 2>/dev/null && \
  echo "Segredo 'senha-postgres' adicionado!"

# Token de API externa
databricks secrets put $PERFIL \
  --scope "apis-externas" \
  --key "token-api-pagamentos" \
  --string-value "${API_TOKEN:-token-de-exemplo}" 2>/dev/null && \
  echo "Segredo 'token-api-pagamentos' adicionado!"

# Credenciais do Azure
databricks secrets put $PERFIL \
  --scope "azure-resources" \
  --key "storage-account-key" \
  --string-value "${STORAGE_KEY:-chave-de-exemplo}" 2>/dev/null && \
  echo "Segredo 'storage-account-key' adicionado!"

databricks secrets put $PERFIL \
  --scope "azure-resources" \
  --key "tenant-id" \
  --string-value "${AZURE_TENANT_ID:-tenant-de-exemplo}" 2>/dev/null && \
  echo "Segredo 'tenant-id' adicionado!"

# =============================================================
# PARTE 4 — LISTAR SEGREDOS
# =============================================================

echo ""
echo "=== Listando segredos (apenas nomes — valores nunca são exibidos) ==="

# Os VALORES dos segredos NUNCA são retornados pela CLI
# Por segurança, só é possível ver os nomes das keys

listar_scope() {
    local scope=$1
    echo ""
    echo "Scope: $scope"
    databricks secrets list $PERFIL --scope $scope 2>/dev/null | \
      python3 -c "
import sys, json
data = json.load(sys.stdin)
segredos = data.get('secrets', [])
if not segredos:
    print('  (vazio)')
else:
    for s in segredos:
        print(f'  - {s[\"key\"]} (última modificação: {s.get(\"last_updated_timestamp\", \"N/A\")})')
" 2>/dev/null || echo "  Falha ao listar."
}

listar_scope "banco-dados"
listar_scope "apis-externas"
listar_scope "azure-resources"

# =============================================================
# PARTE 5 — COMO USAR SECRETS NOS NOTEBOOKS
# =============================================================

echo ""
echo "=== Como usar secrets nos notebooks ==="

cat << 'NOTEBOOK_EXEMPLO'
# ============================================================
# EXEMPLOS DE USO EM NOTEBOOKS DATABRICKS (Python/PySpark)
# ============================================================

# 1. Ler um segredo simples
senha = dbutils.secrets.get(scope="banco-dados", key="senha-postgres")
host = dbutils.secrets.get(scope="banco-dados", key="host-postgres")
usuario = dbutils.secrets.get(scope="banco-dados", key="usuario-postgres")

# 2. Conectar ao banco de dados usando os segredos
connection_string = f"postgresql://{usuario}:{senha}@{host}:5432/banco_producao"

# 3. Montar ADLS Gen2 usando secrets
storage_key = dbutils.secrets.get(scope="azure-resources", key="storage-account-key")
dbutils.fs.mount(
    source="wasbs://raw@meudatalake.blob.core.windows.net",
    mount_point="/mnt/datalake/raw",
    extra_configs={"fs.azure.account.key.meudatalake.blob.core.windows.net": storage_key}
)

# 4. Configurar conexão Spark com ADLS usando secrets
tenant_id = dbutils.secrets.get(scope="azure-resources", key="tenant-id")
client_id = dbutils.secrets.get(scope="azure-resources", key="client-id")
client_secret = dbutils.secrets.get(scope="azure-resources", key="client-secret")

spark.conf.set(f"fs.azure.account.auth.type.meudatalake.dfs.core.windows.net", "OAuth")
spark.conf.set(f"fs.azure.account.oauth.provider.type.meudatalake.dfs.core.windows.net",
               "org.apache.hadoop.fs.azurebfs.oauth2.ClientCredsTokenProvider")
spark.conf.set(f"fs.azure.account.oauth2.client.id.meudatalake.dfs.core.windows.net", client_id)
spark.conf.set(f"fs.azure.account.oauth2.client.secret.meudatalake.dfs.core.windows.net", client_secret)
spark.conf.set(f"fs.azure.account.oauth2.client.endpoint.meudatalake.dfs.core.windows.net",
               f"https://login.microsoftonline.com/{tenant_id}/oauth2/token")

# 5. Listar todos os secrets de um scope (para debug — não mostra os valores!)
for secret_metadata in dbutils.secrets.list(scope="banco-dados"):
    print(f"Key: {secret_metadata.key}")

# IMPORTANTE: Nunca faça print() de um secret em notebooks de produção!
# O Databricks MASCARA automaticamente os valores de secrets nos logs,
# mas é boa prática não printar de propósito.
NOTEBOOK_EXEMPLO

# =============================================================
# PARTE 6 — DELETAR SEGREDOS E SCOPES
# =============================================================

echo ""
echo "=== Removendo segredos ==="

# Deletar uma key específica
# databricks secrets delete $PERFIL \
#   --scope "banco-dados" \
#   --key "senha-antiga"

# Deletar um scope inteiro (e todos os segredos dentro)
# ATENÇÃO: IRREVERSÍVEL! Todos os segredos do scope são perdidos.
# databricks secrets delete-scope $PERFIL --scope "scope-antigo"

echo ""
echo "========================================="
echo "Script de Secrets concluído!"
echo "Próximo passo: execute 07_repos.sh"
echo "========================================="
