#!/bin/bash
# =============================================================
# 02_autenticacao.sh
# Databricks CLI — Autenticação e Gerenciamento de Perfis
#
# Objetivo: Configurar a autenticação da Databricks CLI com
#           Personal Access Tokens e múltiplos perfis.
#
# Formas de autenticação:
#   1. Personal Access Token (PAT) — mais comum
#   2. OAuth (Azure AD / Microsoft Entra ID) — corporativo
#   3. Service Principal — para automação e CI/CD
# =============================================================

# =============================================================
# PASSO 0 — COMO GERAR UM PERSONAL ACCESS TOKEN (PAT)
# =============================================================
# Antes de configurar, você precisa de um token. Gere assim:
#
# 1. Acesse seu workspace Databricks
#    (Ex: https://adb-XXXXXXX.azuredatabricks.net)
#
# 2. Clique no seu usuário (canto superior direito)
#    → "User Settings" → "Developer" → "Access tokens"
#
# 3. Clique em "Generate new token"
#    → Dê um nome descritivo (ex: "databricks-cli-local")
#    → Defina a validade (90 dias é razoável)
#
# 4. Copie o token — ele começa com "dapi"
#    ATENÇÃO: Ele só aparece uma vez!
#
# Exemplo de token: dapi_abcdefgh12345678901234567890ab

# =============================================================
# PARTE 1 — CONFIGURAÇÃO BÁSICA (Perfil DEFAULT)
# =============================================================

echo "=== Configuração da Databricks CLI ==="

# -------------------------------------------------------
# Configuração interativa — solicita host e token via prompt
# Este é o método mais simples para começar
# -------------------------------------------------------
# databricks configure --token
#
# Você será perguntado:
#   Databricks Host (should begin with https://):
#   → https://adb-XXXXXXXXXXXXXXX.azuredatabricks.net
#
#   Token:
#   → dapi_XXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXX

# -------------------------------------------------------
# Configuração via variáveis de ambiente (não-interativa)
# Útil para CI/CD e automação
# -------------------------------------------------------
configurar_default() {
    # Defina essas variáveis no seu ambiente (nunca hardcode em scripts)
    DATABRICKS_HOST="${DATABRICKS_HOST:-https://adb-SEU-WORKSPACE.azuredatabricks.net}"
    DATABRICKS_TOKEN="${DATABRICKS_TOKEN:-dapi_SEU_TOKEN}"

    # Escreve o arquivo de configuração programaticamente
    # Útil em containers, CI/CD, etc.
    cat > ~/.databrickscfg << EOF
[DEFAULT]
host = ${DATABRICKS_HOST}
token = ${DATABRICKS_TOKEN}
EOF

    echo "✓ Perfil DEFAULT configurado"
    echo "  Host: $DATABRICKS_HOST"
}

# =============================================================
# PARTE 2 — CONFIGURAÇÃO COM MÚLTIPLOS PERFIS
# =============================================================
# Quando você tem múltiplos workspaces (dev, homolog, produção),
# use perfis para não precisar reconfigurar o token toda hora.

configurar_multiplos_perfis() {
    echo ""
    echo "=== Configurando múltiplos perfis ==="

    # -------------------------------------------------------
    # Configuração interativa por perfil
    # O --profile define um nome para o ambiente
    # -------------------------------------------------------
    # databricks configure --token --profile dev
    # databricks configure --token --profile homologacao
    # databricks configure --token --profile producao

    # -------------------------------------------------------
    # Ou configure diretamente no arquivo:
    # -------------------------------------------------------
    cat >> ~/.databrickscfg << 'EOF'

[dev]
host = https://adb-DEV.azuredatabricks.net
token = dapi_TOKEN_DEV

[homologacao]
host = https://adb-HML.azuredatabricks.net
token = dapi_TOKEN_HML

[producao]
host = https://adb-PROD.azuredatabricks.net
token = dapi_TOKEN_PRODUCAO
EOF

    echo "✓ Perfis dev, homologacao e producao configurados"
}

# =============================================================
# PARTE 3 — USAR PERFIS NOS COMANDOS
# =============================================================

demonstrar_uso_perfis() {
    echo ""
    echo "=== Exemplos de uso com perfis ==="

    # Listar clusters no ambiente de DEV
    # databricks clusters list --profile dev

    # Executar um job no ambiente de PRODUÇÃO
    # databricks jobs run-now --job-id 123 --profile producao

    # Ver notebooks no ambiente de HOMOLOGAÇÃO
    # databricks workspace ls /Users --profile homologacao

    echo "Sem perfil especificado → usa o [DEFAULT]"
    echo "Com --profile X        → usa o perfil [X]"
}

# =============================================================
# PARTE 4 — AUTENTICAÇÃO COM VARIÁVEIS DE AMBIENTE
# =============================================================
# Alternativa ao arquivo .databrickscfg — ideal para CI/CD
# As variáveis de ambiente sobrescrevem o arquivo de config.

configurar_via_env() {
    echo ""
    echo "=== Variáveis de ambiente para autenticação ==="

    # Exportar variáveis no terminal (válidas apenas nesta sessão)
    # export DATABRICKS_HOST="https://adb-SEU-WORKSPACE.azuredatabricks.net"
    # export DATABRICKS_TOKEN="dapi_SEU_TOKEN"

    # No GitHub Actions:
    # env:
    #   DATABRICKS_HOST: ${{ secrets.DATABRICKS_HOST }}
    #   DATABRICKS_TOKEN: ${{ secrets.DATABRICKS_TOKEN }}

    cat << 'EOF'
Para usar variáveis de ambiente:

export DATABRICKS_HOST="https://adb-XXXXXXX.azuredatabricks.net"
export DATABRICKS_TOKEN="dapi_XXXXXXXXXXXXXXXXXXXXXXXXXX"

# Após exportar, os comandos usam essas variáveis automaticamente
databricks clusters list

# Para adicionar permanentemente ao bash:
echo 'export DATABRICKS_HOST="https://adb-SEU-WORKSPACE.azuredatabricks.net"' >> ~/.bashrc
echo 'export DATABRICKS_TOKEN="dapi_SEU_TOKEN"' >> ~/.bashrc
EOF
}

# =============================================================
# PARTE 5 — VERIFICAR E TESTAR A AUTENTICAÇÃO
# =============================================================

verificar_autenticacao() {
    echo ""
    echo "=== Verificando autenticação ==="

    # Ver o conteúdo do arquivo de configuração (sem mostrar o token completo)
    if [ -f ~/.databrickscfg ]; then
        echo "Arquivo ~/.databrickscfg existe:"
        echo "---"
        # Mostra o arquivo mascarando o token
        sed 's/token = .*/token = dapi_***MASCARADO***/' ~/.databrickscfg
        echo "---"
    else
        echo "Arquivo ~/.databrickscfg não encontrado."
        echo "Execute: databricks configure --token"
    fi

    # Testar a conexão listando os clusters
    echo ""
    echo "Testando conexão (listando clusters)..."
    if databricks clusters list &> /dev/null; then
        echo "✓ Autenticação funcionando!"
        databricks clusters list --output JSON 2>/dev/null | \
          python3 -c "
import sys, json
data = json.load(sys.stdin)
clusters = data.get('clusters', [])
print(f'Clusters encontrados: {len(clusters)}')
for c in clusters[:3]:
    print(f'  - {c[\"cluster_name\"]} ({c[\"state\"]})')
" 2>/dev/null || echo "  (sem clusters criados ainda)"
    else
        echo "✗ Falha na autenticação. Verifique host e token."
    fi
}

# =============================================================
# EXECUÇÃO
# =============================================================

# configurar_default          # Descomente para configurar via script
# configurar_multiplos_perfis # Descomente para múltiplos ambientes
demonstrar_uso_perfis
configurar_via_env
verificar_autenticacao

echo ""
echo "========================================="
echo "Autenticação configurada!"
echo "Próximo passo: execute 03_clusters.sh"
echo "========================================="
