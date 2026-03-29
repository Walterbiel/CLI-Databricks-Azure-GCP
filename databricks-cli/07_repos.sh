#!/bin/bash
# =============================================================
# 07_repos.sh
# Databricks CLI — Git Repos no Databricks
#
# Objetivo: Gerenciar repositórios Git integrados ao workspace
#           Databricks via CLI — clonar, atualizar, branches.
#
# O que são Repos no Databricks?
#   É a integração nativa do Databricks com Git.
#   Você pode clonar repos do GitHub, GitLab, Bitbucket ou
#   Azure DevOps diretamente no workspace, e os notebooks
#   ficam versionados automaticamente.
#
# Fluxo de trabalho típico:
#   1. Dev faz commit no GitHub
#   2. CI/CD chama databricks repos update
#   3. Job do Databricks usa o notebook atualizado
# =============================================================

PERFIL=""

echo "=== Databricks CLI — Git Repos ==="

# =============================================================
# PARTE 1 — CONFIGURAR CREDENCIAIS GIT
# =============================================================

echo ""
echo "=== Configurando credenciais Git ==="

# -------------------------------------------------------
# Antes de clonar repos privados, configure suas credenciais Git.
# Faça isso pelo portal web do Databricks:
# User Settings → Git Integration → Adicionar token Git
#
# OU via API (abaixo):
# -------------------------------------------------------

# Configurar credencial GitHub via API REST
# (A CLI legada não tem comando direto para isso)
# Substitua os valores pelas suas credenciais:
#
# DATABRICKS_HOST=$(grep host ~/.databrickscfg | head -1 | awk '{print $3}')
# DATABRICKS_TOKEN=$(grep token ~/.databrickscfg | head -1 | awk '{print $3}')
#
# curl -X POST "${DATABRICKS_HOST}/api/2.0/git-credentials" \
#   -H "Authorization: Bearer ${DATABRICKS_TOKEN}" \
#   -H "Content-Type: application/json" \
#   -d '{
#     "git_username": "seu-usuario-github",
#     "git_provider": "gitHub",
#     "personal_access_token": "ghp_SEU_TOKEN_GITHUB"
#   }'

# =============================================================
# PARTE 2 — LISTAR REPOS
# =============================================================

echo ""
echo "=== Listando repos ==="

databricks repos list $PERFIL 2>/dev/null | \
  python3 -c "
import sys, json
data = json.load(sys.stdin)
repos = data.get('repos', [])
if not repos:
    print('Nenhum repo encontrado.')
else:
    print(f'Repos encontrados: {len(repos)}')
    for r in repos:
        print(f'  ID:     {r.get(\"id\")}')
        print(f'  Path:   {r.get(\"path\")}')
        print(f'  Branch: {r.get(\"branch\")}')
        print(f'  Commit: {r.get(\"head_commit_id\", \"N/A\")[:8]}...')
        print()
" 2>/dev/null || echo "Configure a autenticação primeiro."

# =============================================================
# PARTE 3 — CRIAR (CLONAR) UM REPO
# =============================================================

echo ""
echo "=== Clonando repo ==="

# -------------------------------------------------------
# Clonar um repositório público do GitHub
# --url: URL do repositório (HTTPS)
# --provider: gitHub, gitLab, bitbucketCloud, azureDevOpsServices
# O repo é clonado em /Repos/[usuario]/ por padrão
# -------------------------------------------------------

# Para repositório público:
# REPO_ID=$(databricks repos create $PERFIL \
#   --url "https://github.com/meu-usuario/pipeline-dados" \
#   --provider "gitHub" \
#   2>/dev/null | python3 -c "import sys,json; print(json.load(sys.stdin).get('id',''))" 2>/dev/null)
# echo "Repo clonado! ID: $REPO_ID"

# -------------------------------------------------------
# Clonar repo do Azure DevOps (mais comum em ambientes corporativos)
# -------------------------------------------------------
# databricks repos create $PERFIL \
#   --url "https://dev.azure.com/organizacao/projeto/_git/repo-dados" \
#   --provider "azureDevOpsServices"

# -------------------------------------------------------
# Clonar repo em um caminho específico do workspace
# -------------------------------------------------------
# databricks repos create $PERFIL \
#   --url "https://github.com/org/projeto-dados" \
#   --provider "gitHub" \
#   --path "/Repos/equipe-dados/projeto-dados"

# =============================================================
# PARTE 4 — ATUALIZAR REPO (GIT PULL)
# =============================================================

echo ""
echo "=== Atualizando repos ==="

# -------------------------------------------------------
# Atualizar para a versão mais recente do branch atual
# Equivalente a 'git pull' no repositório
# Ideal para CI/CD: depois de um merge na main, atualiza o workspace
# -------------------------------------------------------

# Atualizar para o HEAD do branch main
# databricks repos update $PERFIL \
#   --repo-id $REPO_ID \
#   --branch "main"

# -------------------------------------------------------
# Mudar para outro branch
# -------------------------------------------------------
# databricks repos update $PERFIL \
#   --repo-id $REPO_ID \
#   --branch "feature/novo-pipeline"

# -------------------------------------------------------
# Atualizar para um commit específico (fixar versão)
# Útil para garantir reprodutibilidade em produção
# -------------------------------------------------------
# databricks repos update $PERFIL \
#   --repo-id $REPO_ID \
#   --tag "v1.2.0"        # Via tag

# databricks repos update $PERFIL \
#   --repo-id $REPO_ID \
#   --branch "main" \
#   --sha "abc1234defgh"   # Via SHA do commit

# =============================================================
# PARTE 5 — DEPLOY AUTOMATIZADO COM CI/CD
# =============================================================

echo ""
echo "=== Exemplo de deploy CI/CD ==="

cat << 'CICD_EXEMPLO'
# ============================================================
# EXEMPLO: GitHub Actions para deploy no Databricks
# Arquivo: .github/workflows/deploy-databricks.yml
# ============================================================

# name: Deploy para Databricks
#
# on:
#   push:
#     branches: [main]
#
# jobs:
#   deploy:
#     runs-on: ubuntu-latest
#     steps:
#       - name: Instalar Databricks CLI
#         run: pip install databricks-cli
#
#       - name: Configurar credenciais
#         run: |
#           databricks configure --token <<EOF
#           ${{ secrets.DATABRICKS_HOST }}
#           ${{ secrets.DATABRICKS_TOKEN }}
#           EOF
#
#       - name: Atualizar repo no workspace
#         run: |
#           databricks repos update \
#             --repo-id ${{ secrets.REPO_ID_PRODUCAO }} \
#             --branch main
#
#       - name: Executar testes
#         run: |
#           RUN_ID=$(databricks jobs run-now \
#             --job-id ${{ secrets.JOB_ID_TESTES }} \
#             | python3 -c "import sys,json; print(json.load(sys.stdin)['run_id'])")
#           echo "Testes iniciados. Run ID: $RUN_ID"
#
#       - name: Executar pipeline de produção
#         run: |
#           databricks jobs run-now \
#             --job-id ${{ secrets.JOB_ID_PRODUCAO }}
CICD_EXEMPLO

# =============================================================
# PARTE 6 — GERENCIAR E DELETAR REPOS
# =============================================================

echo ""
echo "=== Gerenciando repos ==="

# Ver detalhes de um repo específico
# databricks repos get $PERFIL --repo-id $REPO_ID

# Listar todos os repos do workspace
# databricks repos list $PERFIL

# Deletar um repo do workspace (não apaga no Git remoto)
# databricks repos delete $PERFIL --repo-id $REPO_ID

# =============================================================
# PARTE 7 — WORKFLOW RECOMENDADO PARA TIMES
# =============================================================

cat << 'WORKFLOW'
=================================================================
WORKFLOW RECOMENDADO PARA TIMES DE DADOS COM DATABRICKS + GIT
=================================================================

AMBIENTES:
  /Repos/dev/projeto-dados  → Branch: develop (ambiente de dev)
  /Repos/hml/projeto-dados  → Branch: release (homologação)
  /Repos/prd/projeto-dados  → Branch: main    (produção)

FLUXO:
  1. Desenvolvedor faz mudanças no notebook (branch feature/xxx)
  2. Abre Pull Request para develop
  3. CI/CD atualiza /Repos/dev/ → testes automáticos rodam
  4. PR aprovado → merge para release
  5. CI/CD atualiza /Repos/hml/ → QA valida
  6. Release aprovado → merge para main
  7. CI/CD atualiza /Repos/prd/ → produção atualizada!

COMANDOS CI/CD para cada etapa:
  # Dev (após merge para develop)
  databricks repos update --repo-id $REPO_DEV --branch develop

  # Homologação (após merge para release)
  databricks repos update --repo-id $REPO_HML --branch release

  # Produção (após merge para main)
  databricks repos update --repo-id $REPO_PRD --branch main
=================================================================
WORKFLOW

echo ""
echo "========================================="
echo "Script de Repos concluído!"
echo "Veja os exemplos em: exemplos/"
echo "========================================="
