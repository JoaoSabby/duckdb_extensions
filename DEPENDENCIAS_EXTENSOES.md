# Uso de Python nas extensões

Auditoria de 24/11/2026 para DuckDB v2.0.0 em Linux x86-64. O espelho sincroniza 43 nomes e oferece seis extensões em um pacote local. Dois nomes, `dash` e `duck_lineage`, pertencem a ambos.

## Carregamento dos binários

O sincronizador validou o gzip de 39 dos 43 downloads. Somados aos seis arquivos da release local, foram examinados 45 binários ELF. Nenhum declarou dependência direta de `libpython` em `DT_NEEDED` ou importou símbolos da API C do CPython na tabela dinâmica.

O teste executou `INSTALL` e `LOAD` no CLI nativo, com diretório de usuário isolado por extensão e `PATH` vazio de executáveis. Dos 45 binários, 41 carregaram. A extensão `iceberg` carregou após disponibilizar `avro` e `httpfs`. O teste cobre inicialização. Dependências carregadas sob demanda por funções SQL específicas requerem teste da função.

- Os binários Community de `cronjob`, `fuzzycomplete`, `rapidfuzz` e `stochastic` interromperam a inicialização com instruções para usar Query.Farm. Os quatro binários baixados diretamente da Query.Farm carregaram no mesmo teste.
- O catálogo Community retornou HTTP 404 para `dash`, `hostfs`, `parser_tools` e `tarfs`. A cópia de `dash` da release local carregou.
- O pacote local validado foi o da release existente. A verificação de ELF e o teste de carga não recompilam as extensões.

## Uso nas fontes de origem

O serviço central Community invoca Python para orquestrar builds. Isso se aplica inclusive a extensões escritas inteiramente em C++ ou Rust. O espelho baixa os binários publicados. As tabelas identificam usos adicionais encontrados no código do mantenedor. As revisões das fontes e as releases dos binários podem ter datas distintas. [Workflow central Community](https://github.com/duckdb/community-extensions/blob/main/.github/workflows/build.yml).

### Extensões configuradas ou compiladas localmente

| Extensão | Uso identificado no projeto de origem | Evidência |
|---|---|---|
| `autocomplete` | Sem uso específico identificado no alvo nativo. | [Fonte](https://github.com/duckdb/duckdb/blob/v2.0.0/extension/autocomplete/CMakeLists.txt) |
| `cache_httpfs` | O Makefile usa o interpretador para executar o test runner do DuckDB. | [Fonte](https://github.com/dentiny/duck-read-cache-fs/blob/62191f711413bb3cf50257b60dd4b44b2de0e3a0/Makefile) |
| `cardinal` | Scripts de pesquisa, experimentos e validação. | [Fonte](https://github.com/MaxHalford/cardinal/blob/4fcae2efa9ba7e1b2ed198af92e91599238e777b/research/fitjoin.py) |
| `compression_fs` | Utilitário de inicialização do template. | [Fonte](https://github.com/dentiny/duckdb-compression-filesystem/blob/32834aff1214d1b65947928dc83c7d339c9045d7/scripts/bootstrap-template.py) |
| `cronjob` | Sem uso específico identificado nas fontes examinadas. O pacote Community orienta instalar a versão Query.Farm. | [Fonte](https://github.com/quackscience/duckdb-extension-cronjob/blob/1a8304ef9c98c73e8293525db67eb681b9ceee56/CMakeLists.txt) |
| `dash` | Regeneração da interface. A revisão local compila o C++ já gerado. | [Fonte](https://github.com/gropaul/dash/blob/cb595960e3eb66a578be8d118a23eb575170773a/scripts/build.sh) |
| `databricks` | Servidor simulado e testes de integração com PyArrow. | [Fonte](https://github.com/altertable-ai/duckdb-databricks/blob/f4251bf80648e6b8321e99b251fc4ab4457ab35b/scripts/fake_databricks/server.py) |
| `decimal_arithmetic` | O benchmark de divisão obtém a hora com o interpretador. | [Fonte](https://github.com/duckdb/duckdb-decimal-arithmetic/blob/66d59be49f75bcb164fd4f26b899cf9f075c4c58/scripts/bench_div.sh) |
| `dq` | O Makefile configura ambiente virtual e acrescenta metadados ao binário Rust com as ferramentas de CI. | [Fonte](https://github.com/alitrack/duckdb_dq/blob/3d5e95d24383353a1bd36e20edfa76ee169b805a/Makefile) |
| `duck_lineage` | Suíte de testes de integração e eventos de linhagem. | [Fonte](https://github.com/ilum-cloud/duck_lineage/blob/e4e663cfe1c9a207cd934775c10f63ebd5f946f6/test/conftest.py) |
| `encodings` | Gera as tabelas de conversão e dados de teste. O C++ gerado já acompanha a fonte. | [Fonte](https://github.com/duckdb/duckdb-encodings/blob/HEAD/scripts/converter.py) |
| `excel` | Arquivo auxiliar de configuração do código-fonte. | [Fonte](https://github.com/duckdb/duckdb-excel/blob/HEAD/src/excel/excel_config.py) |
| `finetype` | Empacotamento Community e testes usam ambiente virtual. O projeto também oferece compilação local em Rust. | [Fonte](https://github.com/meridian-online/finetype/blob/47f59e2bf6f1b6d05ce42d3ec8019832e368bb17/.github/workflows/MainDistributionPipeline.yml) |
| `fts` | Geração das tabelas Unicode e testes de regressão. | [Fonte](https://github.com/duckdb/duckdb-fts/blob/HEAD/scripts/generate_unicode_tables.py) |
| `fuzzycomplete` | Utilitário de inicialização do template. | [Fonte](https://github.com/query-farm/fuzzycomplete/blob/b632926cf27221b3afbbdd7b7f2dcc3e55f21601/scripts/bootstrap-template.py) |
| `ggsql` | A compilação local usa CMake e Cargo. O README também documenta clientes alternativos. | [Fonte](https://github.com/posit-dev/ggsql-duckdb/blob/34709d2c079541174be0146c22d45e413cdc7222/CMakeLists.txt) |
| `hostfs` | O workflow do template contém invocações do interpretador. | [Fonte](https://github.com/gropaul/hostFS/blob/29017b23edd9bed0cbd9847c9ba76b84427df1f7/.github/workflows/ExtensionTemplate.yml) |
| `httpfs` | Testes de integração e configuração de desenvolvimento. | [Fonte](https://github.com/duckdb/duckdb-httpfs/blob/HEAD/.github/workflows/IntegrationTests.yml) |
| `iceberg` | Configuração do catálogo de teste, Spark e dados de integração. O binário Linux carregou após instalar a dependência DuckDB avro. | [Fonte](https://github.com/duckdb/duckdb-iceberg/blob/HEAD/.github/workflows/test-local-catalog.yml) |
| `infera` | Ambiente de desenvolvimento e teste de concorrência. O backend de inferência usa Rust. | [Fonte](https://github.com/CogitatorTech/infera/blob/5b70c5c7bfb137b14874db5c642f5a534e0e1c14/test/concurrency/test_concurrency.py) |
| `json_schema` | Utilitário de inicialização do template. | [Fonte](https://github.com/Query-farm/json_schema/blob/HEAD/scripts/bootstrap-template.py) |
| `markdown` | Verificações de vocabulário e conformidade. | [Fonte](https://github.com/teaguesterling/duckdb_markdown/blob/f0d469432cbf9f8128d8087969a18fb8aa26c391/scripts/check_conformance.py) |
| `mlpack` | Extensão e biblioteca de aprendizado de máquina em C++. Sem uso específico identificado no alvo da extensão. | [Fonte](https://github.com/eddelbuettel/duckdb-mlpack/blob/ed1891ddf415491a2c0c24009d7a7b9aed32bead/README.md) |
| `nanoarrow` | Testes de integração com Arrow, dados de teste e benchmarks. | [Fonte](https://github.com/paleolimbot/duckdb-nanoarrow/blob/e390b9b4f8a41e64e41488888defb27d8f1e1421/test/python/test_arrow_ipc_file_writer.py) |
| `oracle` | Pipeline upstream de release sem assinatura e testes de integração. | [Fonte](https://github.com/cofin/duckdb-oracle/blob/d872f52f0a46c38c5f17b29b6e06f4a01eef0426/.github/workflows/release-unsigned.yml) |
| `parser_tools` | Sem uso específico identificado no alvo nativo. O catálogo retornou 404 para o binário examinado. | [Fonte](https://github.com/hotdata-dev/duckdb_extension_parser_tools/blob/6a94f2b261bdca4c8f2f8454697e2f6e7bcea9c5/CMakeLists.txt) |
| `pdf` | O CMake exige o interpretador para incorporar fontes e dados de OCR no binário. | [Fonte](https://github.com/asubbarao/duckdb-pdf/blob/cde4d9d0291d934c3f3565ff75d4305ff9466505/CMakeLists.txt) |
| `pivot_table` | A distribuição upstream usa o interpretador para construir a matriz de plataformas e preparar a publicação. | [Fonte](https://github.com/Alex-Monahan/pivot_table/blob/9852c3ad9af74f4aeb61f7140bd6220fd08fa0c5/.github/workflows/_extension_deploy.yml) |
| `quack` | Benchmarks, cliente de exemplo e testes de concorrência. | [Fonte](https://github.com/duckdb/duckdb-quack/blob/HEAD/scripts/test_concurrent.py) |
| `quackiso` | O catálogo declara a ferramenta de compilação. O Makefile configura ambiente virtual e testes. | [Fonte](https://github.com/tempoloss/quackiso/blob/686d46679c923f6c8895ddcc7e8e50dbb45f8dba/Makefile) |
| `rapidfuzz` | Utilitário do template para inicializar o projeto. | [Fonte](https://github.com/query-farm/rapidfuzz/blob/f26a9693db5037ef1b012f901eeeb771551df664/scripts/bootstrap-template.py) |
| `read_lines` | Utilitário de inicialização do template. | [Fonte](https://github.com/teaguesterling/duckdb_read_lines/blob/63d27fec46a4c9baa98708cc1884329f20a597bf/scripts/bootstrap-template.py) |
| `secret_vault` | Verificação dos dados criptografados em disco. | [Fonte](https://github.com/robert-guangzhou/duckdb-secret-vault/blob/05711e360231f0149a700d664bbfba3a2de50f63/scripts/verify-at-rest.py) |
| `semantic_layer` | Benchmarks de consultas e materializações. | [Fonte](https://github.com/altertable-ai/duckdb-semantic_layer/blob/2b2a186cfb94f6f90ee70fc24e61469975fa1ab7/scripts/bench_semantic_layer.py) |
| `semantic_profile` | O catálogo declara a ferramenta de compilação. O Makefile configura ambiente virtual. Há demonstrações e testes de aceitação. | [Fonte](https://github.com/patricktrainer/duckdb-semantic-profile/blob/5d0a34f1972535ec42b1bada0c55c0b491951699/Makefile) |
| `semantic_views` | O catálogo declara a ferramenta de compilação. O Makefile prepara o motor e executa os testes. | [Fonte](https://github.com/s-layer/duckdb-semantic-views/blob/d5da90461f36d333fa4f00376a185be43ce86474/Makefile) |
| `sheetreader` | O projeto oferece um binding separado para pandas e benchmarks entre clientes. O alvo DuckDB usa C++. | [Fonte](https://github.com/polydbms/sheetreader-duckdb/blob/c201b73ad98bd1d3c64a727d0a24168975308ab8/README.md) |
| `sitting_duck` | O CMake usa o interpretador para regenerar macros SQL quando disponível. Há um cabeçalho pré-gerado. O parser de código usa Tree-sitter. | [Fonte](https://github.com/teaguesterling/sitting_duck/blob/c2a386367fb3e4c0d5b55866322c2ba34fe7db9a/CMakeLists.txt) |
| `stats_duck` | Geração de dados de referência para os testes estatísticos. Há também um adaptador de compilador para Windows. | [Fonte](https://github.com/KoliStat/the-stats-duck/blob/98aa4e305ddd426ba94a1aca0e835edd707e949f/test/cpp/gen_emmeans_fixtures.py) |
| `stochastic` | Geração de testes e inicialização do template. | [Fonte](https://github.com/query-farm/stochastic/blob/50fb2aeb031c26a10b099b4dcfb0729010a7d91f/scripts/generate_tests.py) |
| `talib` | Sem uso específico identificado no alvo nativo da NeueSQL. | [Fonte](https://github.com/neuesql/atm_talib/blob/HEAD/CMakeLists.txt) |
| `tarfs` | A distribuição upstream usa o interpretador para construir a matriz de plataformas e preparar a publicação. | [Fonte](https://github.com/Maxxen/duckdb_tarfs/blob/6d468b45f38f16d58e49032edd76aa76c2a2b078/.github/workflows/_extension_deploy.yml) |
| `toml` | Sem uso específico identificado no alvo nativo. | [Fonte](https://github.com/vergenzt/duckdb-toml/blob/5e9d8c23fde544f0c89e8529f5a628323b941f3e/CMakeLists.txt) |
| `ui` | Sem uso específico identificado no alvo nativo. | [Fonte](https://github.com/duckdb/duckdb-ui/blob/HEAD/CMakeLists.txt) |
| `units` | O catálogo declara a ferramenta de compilação. O Makefile configura ambiente virtual. A CI verifica a configuração e os metadados. | [Fonte](https://github.com/sebastiaan-dev/duckdb-units-rs/blob/5403287d6456414058c63df5427768c88bf8d922/Makefile) |
| `yaml` | Utilitário de inicialização do template. | [Fonte](https://github.com/teaguesterling/duckdb_yaml/blob/0c4bb9048be18b08db271b87e82b868f0a25f196/scripts/bootstrap-template.py) |
| `zipfs` | Sem uso específico identificado no alvo nativo. | [Fonte](https://github.com/isaacbrodsky/duckdb-zipfs/blob/fd9fec45453caef9bd1a89a7f6d92e421da63ca8/CMakeLists.txt) |

### Extensões adicionais citadas no README

Para estas extensões, a avaliação cobre as fontes.

| Extensão | Uso identificado no projeto de origem | Evidência |
|---|---|---|
| `a5` | Utilitário de inicialização do template. | [Fonte](https://github.com/Query-farm/a5/blob/HEAD/scripts/bootstrap-template.py) |
| `airport` | Testes de regressão e utilitário do template. | [Fonte](https://github.com/Query-farm/airport/blob/HEAD/test/python/test_contributor_regressions.py) |
| `ducklake` | Ferramentas de regressão e cobertura. | [Fonte](https://github.com/duckdb/ducklake/blob/HEAD/.github/regression/run.py) |
| `duckpgq` | Testes do cliente e utilitários de desenvolvimento. | [Fonte](https://github.com/cwida/duckpgq-extension/blob/HEAD/test/python/duckpgq_test.py) |
| `icu` | Geração de dados de fuso, colação e testes. | [Fonte](https://github.com/duckdb/duckdb/blob/v2.0.0/extension/icu/scripts/generate_tz_data.py) |
| `json` | Arquivo auxiliar de configuração das fontes. | [Fonte](https://github.com/duckdb/duckdb/blob/v2.0.0/extension/json/json_config.py) |
| `open_prompt` | Utilitário de inicialização do template. | [Fonte](https://github.com/Query-farm/openprompt/blob/HEAD/scripts/bootstrap-template.py) |
| `oraduck` | Testes de CI e benchmarks comparativos de carga no Oracle. | [Fonte](https://github.com/hugues31/oraduck/blob/HEAD/.github/workflows/build.yml) |
| `parquet` | Arquivo auxiliar de configuração das fontes. | [Fonte](https://github.com/duckdb/duckdb/blob/v2.0.0/extension/parquet/parquet_config.py) |
| `postgres` | Testes de dados decimais e medições de tempo. | [Fonte](https://github.com/duckdb/duckdb-postgres/blob/HEAD/test/create-decimal-tables.py) |
| `spatial` | Testes do cliente e geração da referência de funções. | [Fonte](https://github.com/duckdb/duckdb-spatial/blob/HEAD/test/python/test_geoarrow.py) |
