# Sincroniza os binários publicados para uma versão e plataforma do DuckDB.
library(glue)
library(parallel)

#' @title Baixar e validar um binário do catálogo
#' @description Consulta a origem configurada e verifica o fluxo gzip completo.
#' @param i Índice da extensão no catálogo desta execução.
#' @param catalog Catálogo com nome, origem, URL e caminho temporário.
#' @return Linha do relatório com estado, tamanho validado e diagnóstico.
FetchExtension <- function(i, catalog){
  entry <- catalog[i, ]
  logFile <- tempfile()
  on.exit(unlink(logFile))

  # O código HTTP distingue ausência no catálogo de falha de transferência.
  httpCode <- suppressWarnings(system2("curl", shQuote(c(
    curlOptions, "--max-filesize", "2147483647", "--output", entry$path,
    "--write-out", "%{http_code}", entry$url
  )), stdout = TRUE, stderr = logFile))
  exitCode <- attr(httpCode, "status")

  status <- "failed"
  size <- 0
  if(is.null(exitCode)){
    # O gzip verifica também o checksum e o marcador de fim do arquivo.
    if(system2("gzip", c("-t", shQuote(entry$path)), stderr = logFile) == 0L){
      status <- "validated"
      size <- file.size(entry$path)
    }
  } else if(exitCode == 22L && identical(as.character(httpCode[1L]), "404")){
    status <- "unavailable"
  }

  detail <- paste(readLines(logFile, warn = FALSE), collapse = " ")
  data.frame(status, size, detail)
}

#' @title Executar o cliente GitHub com verificação de saída
#' @description Interrompe a publicação quando o GitHub CLI informa uma falha.
#' @param args Argumentos individuais da operação a executar.
#' @return Linhas da saída padrão da operação bem-sucedida.
RunGitHub <- function(args){
  output <- suppressWarnings(system2("gh", shQuote(args), stdout = TRUE, stderr = TRUE))
  if(!is.null(attr(output, "status"))){
    stop(paste(output, collapse = "\n"), call. = FALSE)
  }
  output
}

version <- Sys.getenv("DUCKDB_VERSION")
platform <- Sys.getenv("PLATFORM")
stopifnot(nzchar(version), nzchar(platform))

origins <- c(core = "https://extensions.duckdb.org",
             community = "https://community-extensions.duckdb.org",
             query_farm = "https://duckdb-extensions.query.farm",
             neuesql = "https://neuesql.github.io/atm_talib")
curlOptions <- c("--silent", "--show-error", "--fail", "--location", "--retry", "3",
                 "--proto", "=https", "--proto-redir", "=https",
                 "--connect-timeout", "15", "--max-time", "600")

# O diretório temporário da sessão isola downloads incompletos e origens distintas.
staging <- tempdir()
catalog <- data.frame(name = character(), origin = character())
for(origin in names(origins)){
  setting <- Sys.getenv(glue("{toupper(origin)}_EXTENSIONS"))
  namesFound <- strsplit(trimws(setting), "[[:space:]]+")[[1L]]
  if(length(namesFound) > 0L){
    stopifnot(all(grepl("^[a-z0-9_-]+$", namesFound)))
    catalog <- rbind(catalog, data.frame(name = namesFound, origin = origin))
  }
}

# Em caso de duplicata, prevalece a última origem configurada para o nome.
catalog <- catalog[!duplicated(catalog$name, fromLast = TRUE), ]
catalog <- catalog[order(catalog$name), ]
if(nrow(catalog) == 0L){
  message("Nenhuma extensão configurada.")
  quit(status = 0L)
}

catalog$file <- as.character(glue("{catalog$name}.duckdb_extension.gz"))
catalog$url <- file.path(unname(origins[catalog$origin]), version, platform, catalog$file)
catalog$path <- file.path(staging, catalog$origin, catalog$file)
for(directory in unique(dirname(catalog$path))){
  dir.create(directory, recursive = TRUE, showWarnings = FALSE)
}

# Todos os downloads terminam antes de qualquer alteração nas releases.
rows <- mclapply(seq_len(nrow(catalog)), FetchExtension, catalog = catalog,
                 mc.cores = min(12L, nrow(catalog)))
stopifnot(all(vapply(rows, is.data.frame, logical(1L))))
catalog <- cbind(catalog, do.call(rbind, rows))

writeLines(glue("{catalog$status} {catalog$size} {catalog$url} {catalog$detail}"))
validated <- catalog$status == "validated"
unavailable <- catalog$status == "unavailable"
failed <- catalog$status == "failed"
summaryText <- glue("Validated: {sum(validated)} | Unavailable: {sum(unavailable)} | ",
                    "Failed: {sum(failed)} | Total validated: {round(sum(catalog$size)/1024^2, 1)} MiB")
writeLines(summaryText)
summaryFile <- Sys.getenv("GITHUB_STEP_SUMMARY")
if(nzchar(summaryFile)){
  pending <- catalog[!validated, ]
  report <- c(summaryText, "", glue("- {pending$status}: [{pending$file}]({pending$url})"))
  cat(report, sep = "\n", file = summaryFile, append = TRUE)
}
if(any(failed)){
  stop("Falha de transferência ou de integridade gzip.", call. = FALSE)
}

# A chave pública acompanha a release assinada pela Query.Farm.
keyFile <- file.path(staging, "query_farm", "duckdb-extension-repo.json")
if("query_farm" %in% catalog$origin){
  keyUrl <- file.path(origins["query_farm"], ".well-known", basename(keyFile))
  args <- c(curlOptions, "--max-filesize", "65536", "--output", keyFile, keyUrl)
  stopifnot(system2("curl", shQuote(args)) == 0L)
  keyCheck <- ".signature_keys | type == \"array\" and length > 0 and all(.[]; type == \"string\" and length > 0)"
  stopifnot(system2("jq", shQuote(c("-e", keyCheck, keyFile)), stdout = FALSE) == 0L)
}
if(Sys.getenv("PUBLISH") != "true"){
  quit(status = 0L)
}

# Releases distintas preservam a identificação da autoridade de assinatura.
assets <- catalog[validated, ]
assets$group <- assets$origin
assets$group[assets$origin %in% c("core", "community")] <- "extensions"
assets$group[assets$origin == "query_farm"] <- "query-farm"
repo <- Sys.getenv("GITHUB_REPOSITORY")
for(group in unique(assets$group)){
  paths <- assets$path[assets$group == group]
  if(group == "query-farm"){
    paths <- c(paths, keyFile)
  }
  tag <- glue("{group}-{version}-{platform}")
  endpoint <- glue("repos/{repo}/releases/tags/{tag}")

  # Somente HTTP 404 autoriza criar a release. Outros erros interrompem o envio.
  releaseId <- suppressWarnings(system2("gh", shQuote(c("api", endpoint, "--jq", ".id")),
                                         stdout = TRUE, stderr = TRUE))
  if(!is.null(attr(releaseId, "status"))){
    if(!any(grepl("(HTTP 404)", releaseId, fixed = TRUE))){
      stop(paste(releaseId, collapse = "\n"), call. = FALSE)
    }
    title <- switch(group, extensions = glue("DuckDB {version} extensions ({platform})"),
                    `query-farm` = glue("Query.Farm extensions for DuckDB {version} ({platform})"),
                    neuesql = glue("NeueSQL unsigned extensions for DuckDB {version} ({platform})"))
    RunGitHub(c("release", "create", tag, "--target", Sys.getenv("GITHUB_SHA"),
                "--title", title, "--notes", "Validated DuckDB extension binaries.",
                "--latest=false"))
    releaseId <- RunGitHub(c("api", endpoint, "--jq", ".id"))
  }

  # A consulta paginada permite comparar o SHA-256 de cada ativo já publicado.
  assetUrl <- glue("repos/{repo}/releases/{releaseId}/assets?per_page=100")
  fields <- ".[] | [.name, (.digest // \"\")] | @tsv"
  existing <- RunGitHub(c("api", "--paginate", assetUrl, "--jq", fields))
  digests <- setNames(sub("^[^\t]*\t", "", existing), sub("\t.*$", "", existing))
  hashes <- system2("sha256sum", shQuote(paths), stdout = TRUE)
  stopifnot(is.null(attr(hashes, "status")), length(hashes) == length(paths))
  localDigests <- glue("sha256:{substr(hashes, 1L, 64L)}")
  previous <- unname(digests[basename(paths)])
  changed <- paths[is.na(previous) | previous != localDigests]

  # Lotes de até vinte arquivos limitam o tamanho de cada invocação.
  batches <- split(changed, ceiling(seq_along(changed) / 20L))
  for(batch in batches){
    RunGitHub(c("release", "upload", tag, "--clobber", batch))
  }
  message(glue("{tag}: {length(changed)} arquivo(s) enviado(s)."))
}

# Mantém as URLs raw históricas de yaml e dq depois da publicação bem-sucedida.
compatibility <- assets$group == "extensions" & assets$name %in% c("yaml", "dq")
if(any(compatibility)){
  destination <- file.path(version, platform)
  dir.create(destination, recursive = TRUE, showWarnings = FALSE)
  stopifnot(all(file.copy(assets$path[compatibility], destination, overwrite = TRUE)))
}
