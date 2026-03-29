#!/bin/bash
# =============================================================
# 02_autenticacao.sh
# Azure CLI — Autenticação e Gerenciamento de Identidade
#
# Objetivo: Mostrar todas as formas de autenticação na Azure CLI,
#           desde o login interativo até automação com Service Principal.
#
# Conceitos importantes:
#   - Subscription: Sua "conta" Azure que paga pelos recursos
#   - Tenant: O diretório do Azure Active Directory da sua organização
#   - Service Principal: Conta de serviço para automação (sem usuário humano)
#   - Managed Identity: Autenticação automática dentro do próprio Azure
# =============================================================

# =============================================================
# PARTE 1 — LOGIN INTERATIVO (Para uso humano, dia a dia)
# =============================================================

# -------------------------------------------------------
# Método mais comum — abre o navegador para você fazer login
# Ideal para desenvolvimento local e exploração
# -------------------------------------------------------
echo "=== Login Interativo ==="

az login
# O que acontece:
# 1. A CLI abre o navegador automaticamente
# 2. Você faz login com sua conta Microsoft/corporativa
# 3. O token é salvo localmente em ~/.azure/
# 4. Os próximos comandos já funcionam autenticados

# -------------------------------------------------------
# Login em ambiente sem interface gráfica (servidor, WSL2)
# Gera um código que você usa no navegador de outro dispositivo
# -------------------------------------------------------
# az login --use-device-code

# -------------------------------------------------------
# Login especificando o Tenant (útil quando você tem acesso
# a múltiplas organizações com o mesmo e-mail)
# -------------------------------------------------------
# az login --tenant "ID-DO-TENANT-OU-DOMINIO.onmicrosoft.com"

# =============================================================
# PARTE 2 — GERENCIAR SUBSCRIPTIONS (Assinaturas)
# =============================================================

echo ""
echo "=== Gerenciando Subscriptions ==="

# Listar todas as subscriptions que você tem acesso
# Importante quando seu usuário tem acesso a múltiplos clientes
az account list --output table

# Ver qual subscription está atualmente ativa
az account show

# Ver apenas o ID da subscription ativa (útil em scripts)
az account show --query "id" --output tsv

# -------------------------------------------------------
# Mudar para uma subscription específica
# Use isso quando você tem múltiplas subscriptions e precisa
# trabalhar em uma específica
# -------------------------------------------------------
# az account set --subscription "Nome da Subscription"
# az account set --subscription "00000000-0000-0000-0000-000000000000"  # via ID

# =============================================================
# PARTE 3 — SERVICE PRINCIPAL (Para automação e pipelines)
# =============================================================
# Um Service Principal é como uma "conta de serviço" no Azure.
# É a forma correta de autenticar scripts automáticos, CI/CD,
# pipelines de dados e aplicações — sem precisar de um usuário humano.

echo ""
echo "=== Service Principal ==="

# -------------------------------------------------------
# Criar um Service Principal com permissão de Contributor
# na subscription inteira (ou em um resource group específico)
# -------------------------------------------------------
# az ad sp create-for-rbac \
#   --name "sp-pipeline-dados" \
#   --role Contributor \
#   --scopes /subscriptions/$SUBSCRIPTION_ID
#
# Saída esperada (guarde esses valores com segurança!):
# {
#   "appId": "aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee",     <- APP_ID / CLIENT_ID
#   "displayName": "sp-pipeline-dados",
#   "password": "SenhaGeradaAutomaticamente~123",         <- CLIENT_SECRET
#   "tenant": "ffffffff-0000-1111-2222-333333333333"      <- TENANT_ID
# }

# -------------------------------------------------------
# Login com Service Principal
# Use este método em scripts, pipelines CI/CD, cronjobs, etc.
# As credenciais devem estar em variáveis de ambiente — NUNCA hardcoded
# -------------------------------------------------------
# export APP_ID="seu-app-id"
# export APP_SECRET="seu-secret"
# export TENANT_ID="seu-tenant-id"
#
# az login --service-principal \
#   --username $APP_ID \
#   --password $APP_SECRET \
#   --tenant $TENANT_ID

# -------------------------------------------------------
# Login com arquivo de certificado (mais seguro que senha)
# Ideal para ambientes de produção
# -------------------------------------------------------
# az login --service-principal \
#   --username $APP_ID \
#   --tenant $TENANT_ID \
#   --password /caminho/para/certificado.pem

# =============================================================
# PARTE 4 — GERENCIAR PERMISSÕES (RBAC)
# =============================================================
# RBAC = Role-Based Access Control
# É o sistema de permissões do Azure.
# Você atribui ROLES (papéis) a usuários, grupos ou Service Principals.

echo ""
echo "=== Gerenciando Permissões RBAC ==="

# Listar os papéis do usuário logado na subscription atual
az role assignment list \
  --assignee $(az account show --query "user.name" --output tsv) \
  --output table

# -------------------------------------------------------
# Atribuir papel a um usuário ou Service Principal
# Papéis comuns para dados:
#   - Reader: Apenas leitura (bom para analistas)
#   - Contributor: Criar e gerenciar recursos (bom para engenheiros)
#   - Storage Blob Data Contributor: Ler/escrever em Blob Storage
#   - Storage Blob Data Reader: Apenas ler Blob Storage
# -------------------------------------------------------
# az role assignment create \
#   --assignee "usuario@empresa.com" \
#   --role "Storage Blob Data Contributor" \
#   --scope "/subscriptions/$SUBSCRIPTION_ID/resourceGroups/meu-grupo-dados"

# -------------------------------------------------------
# Escopo das permissões — do mais amplo ao mais restrito:
# /subscriptions/{id}                              <- Toda a subscription
# /subscriptions/{id}/resourceGroups/{rg}          <- Resource Group específico
# /subscriptions/{id}/resourceGroups/{rg}/providers/Microsoft.Storage/storageAccounts/{conta}  <- Storage específico
# -------------------------------------------------------

# =============================================================
# PARTE 5 — VERIFICAR STATUS E LOGOUT
# =============================================================

echo ""
echo "=== Status de Autenticação ==="

# Ver detalhes completos da conta logada
az account show

# Ver o token atual (útil para debug de autenticação)
# az account get-access-token

# -------------------------------------------------------
# Logout — limpa as credenciais locais
# Use quando estiver em um computador compartilhado ou
# quiser trocar de conta
# -------------------------------------------------------
# az logout

echo ""
echo "========================================="
echo "Autenticação configurada com sucesso!"
echo "Próximo passo: execute 03_storage.sh"
echo "========================================="
