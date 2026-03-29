# CLI para Dados — Azure, Databricks e GCP

> Guia completo e prático de linha de comando para engenheiros, analistas e cientistas de dados que trabalham com Azure, Databricks e Google Cloud Platform.

---

## Sumário

- [Visão Geral](#visão-geral)
- [Para Quem é Este Guia](#para-quem-é-este-guia)
- [Estrutura do Repositório](#estrutura-do-repositório)
- [Pré-requisitos Gerais](#pré-requisitos-gerais)
- [Como Usar Este Guia](#como-usar-este-guia)
- [Azure CLI — Resumo](#azure-cli--resumo)
- [Databricks CLI — Resumo](#databricks-cli--resumo)
- [GCP CLI — Resumo](#gcp-cli--resumo)
- [Comparativo das Ferramentas](#comparativo-das-ferramentas)
- [Casos de Uso em Dados](#casos-de-uso-em-dados)
- [Boas Práticas Gerais](#boas-práticas-gerais)
- [Possíveis Melhorias](#possíveis-melhorias)
- [Autor](#autor)

---

## Visão Geral

Este repositório é um **guia de referência prático** para o uso de interfaces de linha de comando (CLI) nas três principais plataformas de dados usadas no mercado:

| Ferramenta | CLI Oficial | Foco Principal |
|---|---|---|
| Microsoft Azure | `az` (Azure CLI) | Data Lake, SQL, Synapse, Data Factory |
| Databricks | `databricks` (Databricks CLI) | Clusters, Jobs, DBFS, Secrets, Repos |
| Google Cloud Platform | `gcloud` (Google Cloud SDK) | BigQuery, GCS, Dataflow, Dataproc |

A proposta é simples: **você aprende os comandos que realmente importam para quem trabalha com dados**, com exemplos funcionais, explicações linha a linha e casos de uso reais.

---

## Para Quem é Este Guia

- **Engenheiro de Dados** que precisa automatizar pipelines via terminal
- **Analista de Dados** que quer executar queries e mover arquivos sem abrir o console web
- **Cientista de Dados** que precisa subir clusters, jobs e modelos por script
- **DevOps / DataOps** que automatiza deploys e infraestrutura de dados
- **Estudante** que quer aprender as CLIs do zero com exemplos reais

---

## Estrutura do Repositório

```
cli-azure-databricks-gcp/
│
├── README.md                          # Este arquivo — visão geral do projeto
├── .gitignore                         # Arquivos ignorados pelo Git
├── requirements.txt                   # Dependências Python auxiliares
│
├── azure-cli/                         # Tudo sobre Azure CLI (az)
│   ├── README.md                      # Guia completo da Azure CLI
│   ├── 01_instalacao_configuracao.sh  # Instalação e setup inicial
│   ├── 02_autenticacao.sh             # Login, service principal, tenant
│   ├── 03_storage.sh                  # Azure Blob Storage e Data Lake
│   ├── 04_bancos_dados.sh             # Azure SQL, Cosmos DB, PostgreSQL
│   ├── 05_data_factory.sh             # Azure Data Factory via CLI
│   ├── 06_synapse.sh                  # Azure Synapse Analytics via CLI
│   └── exemplos/
│       ├── pipeline_ingestao.sh       # Exemplo completo de ingestão
│       └── automacao_storage.sh       # Automação de cópia e movimentação
│
├── databricks-cli/                    # Tudo sobre Databricks CLI
│   ├── README.md                      # Guia completo da Databricks CLI
│   ├── 01_instalacao_configuracao.sh  # Instalação e setup inicial
│   ├── 02_autenticacao.sh             # Token, perfis, workspace
│   ├── 03_clusters.sh                 # Criação e gestão de clusters
│   ├── 04_jobs.sh                     # Criação e execução de jobs
│   ├── 05_dbfs.sh                     # Databricks File System
│   ├── 06_secrets.sh                  # Gerenciamento de segredos
│   ├── 07_repos.sh                    # Git Repos no Databricks
│   └── exemplos/
│       ├── pipeline_completo.sh       # Pipeline end-to-end no Databricks
│       └── deploy_notebook.sh         # Deploy automatizado de notebooks
│
├── gcp-cli/                           # Tudo sobre Google Cloud SDK (gcloud)
│   ├── README.md                      # Guia completo da GCP CLI
│   ├── 01_instalacao_configuracao.sh  # Instalação e setup inicial
│   ├── 02_autenticacao.sh             # Login, service account, projetos
│   ├── 03_gcs_storage.sh              # Google Cloud Storage (gsutil/gcloud)
│   ├── 04_bigquery.sh                 # BigQuery via bq e gcloud
│   ├── 05_dataflow.sh                 # Dataflow jobs via CLI
│   ├── 06_dataproc.sh                 # Dataproc clusters e jobs Spark
│   └── exemplos/
│       ├── pipeline_bigquery.sh       # Pipeline completo com BigQuery
│       └── automacao_gcs.sh           # Automação de buckets e arquivos
│
├── docs/
│   ├── comparativo_ferramentas.md     # Tabela comparativa das três CLIs
│   └── casos_uso_dados.md             # Casos de uso reais por perfil
│
└── scripts/
    ├── validar_instalacoes.sh         # Verifica se as CLIs estão instaladas
    └── cheatsheet.sh                  # Comandos mais usados no dia a dia
```

---

## Pré-requisitos Gerais

Antes de começar, você precisa ter:

- **Sistema Operacional**: Linux, macOS ou Windows com WSL2 ou Git Bash
- **Terminal**: Bash, Zsh ou PowerShell (para Windows)
- **Python 3.8+**: Necessário para a Databricks CLI e scripts auxiliares
- **pip**: Gerenciador de pacotes Python
- **Git**: Para clonar e versionar

Para verificar se as CLIs já estão instaladas:

```bash
# Verificar Azure CLI
az --version

# Verificar Databricks CLI
databricks --version

# Verificar Google Cloud SDK
gcloud --version
bq --version
gsutil --version
```

Ou rode o script de validação automática:

```bash
bash scripts/validar_instalacoes.sh
```

---

## Como Usar Este Guia

Cada ferramenta está organizada em sua própria pasta com uma sequência lógica de aprendizado:

```
1. Instalação e Configuração
2. Autenticação
3. Comandos de Storage / Armazenamento
4. Comandos de Banco de Dados / Processamento
5. Serviços específicos de dados
6. Exemplos práticos completos
```

**Recomendação de uso:**

1. Comece pelo `README.md` de cada ferramenta
2. Siga os scripts numerados em ordem
3. Leia os comentários dentro de cada script — eles explicam cada comando
4. Depois passe para os exemplos práticos na pasta `exemplos/`

---

## Azure CLI — Resumo

A **Azure CLI** (`az`) é a ferramenta oficial da Microsoft para gerenciar todos os recursos do Azure via terminal.

**Serviços de dados cobertos neste guia:**
- Azure Blob Storage e Azure Data Lake Storage Gen2 (ADLS)
- Azure SQL Database e Azure Database for PostgreSQL
- Azure Cosmos DB
- Azure Data Factory (ADF)
- Azure Synapse Analytics

[Ver guia completo da Azure CLI →](azure-cli/README.md)

---

## Databricks CLI — Resumo

A **Databricks CLI** é a ferramenta oficial para gerenciar workspaces Databricks via terminal — clusters, jobs, DBFS, secrets e muito mais.

**Recursos cobertos neste guia:**
- Clusters (criar, iniciar, parar, deletar)
- Jobs (criar, executar, monitorar)
- DBFS — Databricks File System
- Secrets e Scope de segredos
- Repos Git integrados ao workspace

[Ver guia completo da Databricks CLI →](databricks-cli/README.md)

---

## GCP CLI — Resumo

O **Google Cloud SDK** fornece três ferramentas principais:
- `gcloud` — gerenciamento geral de recursos GCP
- `gsutil` — Google Cloud Storage
- `bq` — BigQuery

**Serviços de dados cobertos neste guia:**
- Google Cloud Storage (GCS)
- BigQuery (tabelas, queries, carga de dados)
- Dataflow (pipelines Apache Beam)
- Dataproc (clusters Spark gerenciados)

[Ver guia completo da GCP CLI →](gcp-cli/README.md)

---

## Comparativo das Ferramentas

| Característica | Azure CLI | Databricks CLI | GCP CLI (gcloud) |
|---|---|---|---|
| Instalação | `pip` ou instalador | `pip` | Instalador SDK |
| Autenticação | `az login` | Token PAT | `gcloud auth login` |
| Storage | Blob / ADLS | DBFS | GCS (gsutil) |
| SQL / Analytics | Azure SQL, Synapse | Delta Lake, SQL Warehouse | BigQuery (bq) |
| Processamento | ADF, Synapse Pipelines | Clusters Spark, Jobs | Dataflow, Dataproc |
| Secrets | Key Vault | Secrets API | Secret Manager |
| Formato de config | JSON, YAML | JSON, YAML | JSON, YAML |
| Suporte a Service Account | Service Principal | Service Principal | Service Account |

[Ver comparativo detalhado →](docs/comparativo_ferramentas.md)

---

## Casos de Uso em Dados

| Cenário | Ferramenta Indicada |
|---|---|
| Mover arquivos para Data Lake | Azure CLI ou GCP CLI |
| Criar e executar job Spark | Databricks CLI |
| Executar query em produção | GCP CLI (bq) ou Azure CLI |
| Automatizar pipeline de dados | Azure CLI (ADF) ou Databricks CLI |
| Monitorar clusters ativos | Databricks CLI |
| Gerenciar permissões e roles | Azure CLI ou GCP CLI |
| Deploy de notebooks | Databricks CLI |

[Ver casos de uso completos →](docs/casos_uso_dados.md)

---

## Boas Práticas Gerais

```bash
# 1. Nunca salve credenciais em scripts — use variáveis de ambiente
export AZURE_SUBSCRIPTION_ID="sua-subscription"
export DATABRICKS_TOKEN="seu-token"
export GOOGLE_PROJECT_ID="seu-projeto"

# 2. Sempre defina um recurso padrão para evitar repetição
az configure --defaults group=meu-grupo location=brazilsouth

# 3. Use --output para formatar a saída conforme sua necessidade
az storage blob list --output table   # Saída em tabela legível
az storage blob list --output json    # Saída em JSON para scripts
az storage blob list --output tsv     # Saída em TSV para pipelines

# 4. Use --query para filtrar resultados com JMESPath (Azure/GCP)
az vm list --query "[?location=='brazilsouth'].name" --output tsv

# 5. Versione seus scripts de CLI no Git — eles são infraestrutura
```

---

## Possíveis Melhorias

- [ ] Adicionar exemplos com Terraform para provisionar recursos antes da CLI
- [ ] Incluir seção sobre Azure CLI com Managed Identity (sem senha)
- [ ] Adicionar exemplos de CI/CD com GitHub Actions usando as CLIs
- [ ] Criar seção de troubleshooting com erros comuns
- [ ] Incluir exemplos com variáveis de ambiente para cada ferramenta
- [ ] Adicionar exemplos de uso com Python subprocess para automação avançada
- [ ] Criar cheatsheet em PDF para download

---

## Autor

**Walter Gonzaga**

| Canal | Link |
|-------|------|
| YouTube | [@gonzagadosdados](https://www.youtube.com/@gonzagadosdados) |
| Instagram | [@walter.codadados](https://www.instagram.com/walter.codadados) |
| LinkedIn | [walter-gonzaga](https://www.linkedin.com/in/walter-gonzaga) |
| GitHub | [Walterbiel](https://github.com/Walterbiel) |

---

> Este repositório é mantido com fins educacionais e de referência prática. Contribuições são bem-vindas via Pull Request.
