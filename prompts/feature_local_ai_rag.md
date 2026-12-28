# Local AI, Multi-Provider LLM and RAG Integration

## 1. Objective

Extend the existing application to include a secure, modular, scalable, local-first AI subsystem supporting:

- Multiple LLM servers and models.
- Multiple embedding servers and models.
- Multiple vector database providers.
- Retrieval-Augmented Generation (RAG).
- Automatic endpoint discovery and model selection.
- Primary and fallback endpoint routing.
- AI-powered analysis of existing application data, tests, results, logs, and documentation.
- Centralized administration, monitoring, and configuration.

The implementation must be provider-agnostic and designed so that additional AI inference engines, embedding providers, and vector databases can be added without modifying the application's core business logic.

All persistent configuration settings must be stored in the application's existing local SQLite database.

## 2. Existing Application Assessment

Before implementing changes:

- Analyze the existing codebase, architecture, dependencies, database schema, authentication, authorization, APIs, and frontend framework.
- Identify existing functionality that can be reused.
- Identify application data that would benefit from AI analysis and RAG.
- Follow existing coding conventions, design patterns, and UI styling.
- Avoid unnecessary dependencies, duplicated functionality, and major architectural changes.
- Preserve backward compatibility.
- Use non-destructive database migrations.
- Document the proposed implementation plan and architectural decisions.
- Identify security, performance, scalability, and compatibility concerns.

Do not rewrite the application or replace its existing technology stack unless explicitly authorized.

The application must remain fully functional when AI capabilities are disabled or unavailable.

## 3. Centralized AI Service Architecture

Create a centralized AI service layer responsible for:

- LLM provider management.
- Embedding provider management.
- Vector database management.
- Model discovery.
- Capability discovery.
- Request routing.
- Connection pooling.
- Health monitoring.
- Automatic failover.
- Request queuing.
- Retry management.
- Streaming responses.
- RAG orchestration.
- Context management.
- Usage tracking.
- Error handling.
- Security enforcement.

Application components must communicate through this centralized service rather than directly communicating with individual AI providers.

Implement standardized provider interfaces and adapters.

Use asynchronous processing where supported by the existing application framework.

Do not introduce mandatory external services such as Redis, Kubernetes, or message brokers. Allow these to be integrated later if required.

## 4. Admin Settings — AI Configuration

Extend the existing Admin Settings page with a new section named "AI & RAG".

Organize it into the following tabs or equivalent sections:

- Overview
- LLM Endpoints
- Embedding Endpoints
- Vector Databases
- Routing & Failover
- Knowledge Base
- RAG Configuration
- Prompts
- Security & Privacy
- Usage & Performance
- Diagnostics

Maintain the existing application's design language and responsive layout.

Only authorized administrators may modify AI configurations.

Provide a global enable/disable setting for AI functionality.

## 5. LLM Provider Support

Support the following providers through modular adapters:

- Ollama
- llama.cpp
- vLLM
- TensorFold
- LocalAI
- LM Studio
- SGLang
- Hugging Face Text Generation Inference
- NVIDIA NIM
- Generic OpenAI-compatible endpoints
- Custom REST API providers through explicitly configured adapters

Use native provider APIs where appropriate and OpenAI-compatible APIs where supported.

Do not assume that every provider implements every API or model parameter.

Implement capability detection and gracefully disable unsupported functionality.

The generic OpenAI-compatible adapter should allow additional inference engines to be integrated without requiring a dedicated adapter when their APIs are compatible.

## 6. LLM Endpoint Configuration

Allow administrators to create, edit, clone, delete, enable, disable, test, and reorder multiple LLM endpoints.

Do not impose an arbitrary hard-coded endpoint limit.

Each endpoint should support the following settings:

### Connection Settings

- Friendly endpoint name.
- Description.
- Provider/server type.
- Server hostname, IPv4 address, or IPv6 address.
- Port.
- HTTP or HTTPS.
- Configurable API base path.
- Optional custom API paths.
- Authentication type:
  - No authentication.
  - Bearer token.
  - API key header.
  - Additional authentication methods through provider adapters.
- API token or key.
- TLS certificate verification, enabled by default.
- Optional custom trusted CA certificate.
- Enabled/disabled status.

Display the resolved API base URL.

Normalize URLs and prevent malformed or duplicate API paths.

### Model Settings

- Available models discovered from the endpoint.
- Selected model.
- Optional manually specified model identifier.
- Model context window.
- Maximum input tokens.
- Maximum output tokens.
- Temperature, default 0.2 where supported.
- Top P.
- Top K.
- Frequency penalty.
- Presence penalty.
- Repetition penalty.
- Reasoning effort, where supported.
- Streaming enable/disable.
- Structured JSON output, where supported.
- Optional provider-specific parameters.

Allow multiple model profiles to use the same physical endpoint without duplicating connection credentials.

Distinguish between model capabilities reported by the server, capabilities verified through testing, and administrator-configured values.

### Performance Settings

- Request timeout: default 330 seconds.
- Connection timeout: default 10 seconds.
- Configurable streaming inactivity timeout.
- Maximum concurrent requests.
- Maximum queued requests.
- Maximum queue wait time.
- Retry count.
- Retry backoff.
- Rate limits.
- Health check interval: default 60 seconds.
- Circuit breaker configuration.

Validate all settings before saving.

Avoid sending unsupported model parameters to providers.

## 7. Endpoint and Model Discovery

Provide a "Discover Models" or "Probe Endpoint" button.

The discovery process should:

1. Validate the endpoint configuration.
2. Establish a connection.
3. Verify authentication.
4. Identify the available API capabilities.
5. Retrieve the list of available models.
6. Identify generation and embedding models where possible.
7. Retrieve available model metadata.
8. Display discovered models in a searchable selection list.

Support appropriate provider-specific discovery APIs, including OpenAI-compatible model listing and Ollama native model discovery.

Allow manual model configuration when automatic discovery is unavailable.

Do not automatically download, load, or unload models on remote servers without explicit administrator authorization.

Provide an independent "Test Model" button.

The test should display:

- Connection status.
- Authentication status.
- Model availability.
- Test response.
- Total response time.
- Time to first token, when measurable.
- Input and output token counts, when available.
- Tokens per second, when measurable.
- Structured output support, if tested.
- Streaming support, if tested.
- Sanitized error details.

Never expose credentials in test results.

## 8. Multi-Endpoint Routing and Failover

Support multiple independently configured endpoints and model profiles.

Allow each model profile to be assigned one or more roles:

- Primary LLM.
- Fallback LLM.
- RAG generation.
- General AI assistant.
- Test analysis.
- Data extraction.
- Summarization.
- Structured output.
- Reasoning.
- Classification.
- Custom application-specific roles.

Allow multiple endpoints within each role.

Support the following routing strategies:

- Primary with ordered fallback.
- Priority-based routing.
- Round-robin.
- Weighted round-robin.
- Least active requests.
- Lowest measured latency.
- Capability-based routing.

Default to primary with ordered fallback.

Provide configurable endpoint priorities and routing weights.

Implement automatic failover for:

- Connection failures.
- Unavailable servers.
- Request timeouts.
- Model unavailability.
- Eligible server-side errors.
- Rate limiting.
- Open circuit breakers.

Do not retry permanent validation errors or authentication failures indefinitely.

Use exponential backoff with jitter and respect provider retry instructions.

Do not silently restart a partially streamed response on another model. Clearly identify interrupted responses and provide an explicit retry mechanism.

Implement a total request deadline so that retries and fallback attempts cannot multiply the request timeout indefinitely.

Automatically restore recovered endpoints to service after successful health checks.

Provide endpoint status indicators:

- Healthy
- Degraded
- Busy
- Unavailable
- Authentication Failed
- Disabled
- Unknown

Track endpoint health and performance independently.

## 9. Embedding Model Management

Create an independent Embedding Endpoints configuration section.

Support multiple embedding endpoints using the same connection, authentication, encryption, discovery, testing, and health monitoring architecture as LLM endpoints.

Additional embedding-specific settings should include:

- Embedding model name.
- Embedding dimensions.
- Maximum input length.
- Batch size.
- Maximum concurrent requests.
- Normalization settings.
- Query prefix, if required by the model.
- Document prefix, if required by the model.
- Request timeout.
- Primary/fallback assignment.
- Priority.
- Supported input types.

Automatically detect embedding dimensions by performing a test embedding where supported.

Validate that returned embeddings contain finite numeric values and match the configured dimensions.

Allow embedding providers to operate independently of LLM providers.

### Embedding Compatibility Requirements

Never assume that two embedding models are compatible merely because they have identical dimensions.

Maintain an embedding profile identifier that includes:

- Model identity and version, when available.
- Embedding dimensions.
- Normalization configuration.
- Query and document prefixes.
- Relevant preprocessing settings.

Only allow transparent embedding failover between verified compatible embedding profiles.

If an administrator selects an incompatible embedding model:

- Warn that existing vectors cannot be safely reused.
- Require a separate vector collection or reindexing.
- Support background reindexing.
- Preserve the previous index until the replacement is validated.
- Allow rollback to the previous embedding profile.

Never silently mix incompatible embeddings in the same collection.

## 10. Vector Database Integration

Implement a provider-agnostic vector storage abstraction.

Support the following vector database providers:

- SQLite-vec.
- Qdrant.
- ChromaDB.
- Milvus.
- PostgreSQL with pgvector.
- Additional providers through modular adapters.

Implement SQLite-vec as the preferred default for small, self-contained deployments, subject to platform compatibility.

Do not require an external vector database to enable basic RAG functionality.

External vector databases must be optional.

Allow multiple vector database configurations and knowledge collections.

### Vector Database Settings

- Friendly name.
- Provider type.
- Hostname/IP address.
- Port.
- Protocol.
- Local database path, where applicable.
- Database name.
- Collection/index name.
- Authentication type.
- Encrypted credentials.
- TLS verification.
- Embedding profile.
- Vector dimensions.
- Distance metric:
  - Cosine similarity.
  - Euclidean distance.
  - Dot product.
- Index configuration.
- Batch insertion size.
- Connection timeout.
- Request timeout.
- Enabled/disabled status.

Provide:

- Test Connection.
- Discover Collections.
- Create Collection.
- Collection Statistics.
- Reindex Collection.
- Delete Collection, with confirmation.
- Validate Index.
- Backup and Restore, where supported.

Do not automatically delete existing collections.

Support metadata filtering, vector search, and hybrid retrieval where supported.

Implement explicit capability detection for each vector database provider.

Allow vector database migration through a controlled background process with validation and rollback.

Do not assume that multiple vector databases contain identical data. Only permit automatic read failover between verified synchronized collections.

## 11. SQLite Configuration and Persistence

Store all persistent AI subsystem configuration in the existing application SQLite database.

Use the existing ORM and migration framework where available.

Create normalized tables or equivalent data structures for:

- AI providers.
- AI endpoints.
- Encrypted credentials.
- Model profiles.
- Model capabilities.
- Embedding profiles.
- Vector database configurations.
- Knowledge collections.
- Routing policies.
- Endpoint role assignments.
- RAG settings.
- Prompt templates.
- Indexed documents.
- Document chunks and metadata.
- Indexing jobs.
- Endpoint health summaries.
- Usage statistics.
- Administrative audit events.

Use foreign keys, appropriate indexes, uniqueness constraints, and transactional updates.

Use stable identifiers rather than relying on provider names or hostnames as primary keys.

Enable SQLite WAL mode and an appropriate busy timeout where compatible with the existing deployment.

Do not store unnecessary duplicate data.

When using external vector databases, retain configuration and indexing metadata in SQLite while storing vectors in the configured vector database.

Avoid storing high-volume inference logs or complete prompts indefinitely.

## 12. Credential Encryption and Key Management

All API keys, bearer tokens, passwords, and other sensitive credentials must be encrypted at rest.

Use authenticated encryption through an established cryptographic library.

Preferred algorithms:

- AES-256-GCM.
- XChaCha20-Poly1305, where supported by a maintained library.

Requirements:

- Use a cryptographically secure random nonce for each encryption operation.
- Never reuse nonces with the same encryption key.
- Store ciphertext, nonce, authentication tag where applicable, and key version.
- Store the master encryption key outside SQLite.
- Obtain the master key from a protected environment variable, operating system secret store, restricted secret file, or supported secret management service.
- Never hard-code encryption keys.
- Never store the encryption key alongside encrypted credentials in the same database.
- Support key rotation.
- Support secure backup and recovery of encryption keys.
- Fail securely if the encryption key is unavailable.
- Never silently generate a replacement key that makes existing credentials inaccessible.
- Decrypt credentials only when required for an outbound request.
- Mask credentials in the web interface.
- Never return decrypted credentials through application APIs.
- Redact credentials from logs, exceptions, diagnostics, and exported configurations.

Allow administrators to replace or remove credentials without revealing the existing value.

Document secure installation and key recovery procedures.

## 13. Retrieval-Augmented Generation (RAG)

Implement a complete local-first RAG pipeline.

The RAG subsystem should allow users to ask natural-language questions about existing application data.

Potential knowledge sources include:

- Test definitions.
- Test results.
- Historical test runs.
- Reports.
- Application logs.
- Configuration records.
- Documentation.
- Error messages.
- Troubleshooting information.
- User-uploaded documents.
- Other relevant application-specific records.

Analyze the existing application to determine which sources are applicable.

Implement extensible data source adapters.

Do not index credentials, authentication tokens, private keys, or other sensitive information by default.

### RAG Ingestion Pipeline

Implement the following stages:

1. Identify authorized data sources.
2. Extract and normalize content.
3. Remove unnecessary or sensitive information.
4. Generate document metadata.
5. Calculate content hashes.
6. Detect duplicate or unchanged content.
7. Split content into meaningful chunks.
8. Generate embeddings in batches.
9. Store vectors and metadata.
10. Validate indexing results.
11. Update indexing status.

Support incremental indexing.

Do not re-embed unchanged documents.

When source data is updated or deleted, update or remove the corresponding vector records.

Provide background indexing with progress indicators, cancellation, retries, and resumable jobs.

Do not block normal application functionality while indexing.

### Document Chunking

Support configurable chunking strategies:

- Token-based.
- Paragraph-based.
- Sentence-based.
- Markdown-aware.
- Code-aware.
- Structured JSON-aware.
- Application-record-aware.

Suggested defaults:

- Chunk size: 512 tokens.
- Chunk overlap: 64 tokens.

Adjust chunk sizes according to the selected embedding model and source data structure.

Preserve source identifiers and relationships between chunks.

### Metadata

Associate indexed content with relevant metadata:

- Source type.
- Source record identifier.
- Document identifier.
- Test identifier, where applicable.
- Test run identifier.
- Creation timestamp.
- Modification timestamp.
- Content hash.
- Chunk identifier.
- Embedding profile.
- Collection identifier.
- User or tenant ownership.
- Access permissions.
- Relevant application-specific tags.

## 14. RAG Retrieval and Context Management

Implement configurable retrieval strategies:

- Semantic vector search.
- Keyword search.
- Hybrid search.
- Metadata-filtered search.
- Optional reranking.
- Optional query rewriting.
- Optional multi-query retrieval.

Use SQLite FTS5 for local keyword search where available.

Support Reciprocal Rank Fusion or an equivalent approach for combining keyword and semantic search results.

Provide optional reranking through a configurable local reranker model or endpoint.

Suggested default settings:

- Initial retrieval candidates: 20.
- Final context chunks: 5.
- Maximum context chunks: 10.
- Hybrid search: enabled where supported.
- Reranking: optional.
- Query rewriting: disabled by default.
- Configurable minimum relevance threshold.
- Configurable context token budget.

Calibrate relevance thresholds for the selected retrieval provider and scoring method rather than assuming universal similarity scores.

Before generating a response:

- Enforce user permissions during retrieval.
- Remove duplicate context.
- Rank relevant records.
- Apply metadata filters.
- Respect the LLM context window.
- Reserve sufficient tokens for the generated response.
- Include source identifiers.
- Prevent excessive context growth.

For exact numerical values, statistics, dates, and structured test results, prefer authorized application APIs or deterministic database queries over vector similarity search.

Do not allow an LLM to execute arbitrary SQL.

## 15. AI Assistant and Application Integration

Add an optional AI assistant interface that follows the application's existing design.

Allow users to:

- Ask general questions.
- Ask questions about application data.
- Analyze test results.
- Compare historical tests.
- Identify trends and anomalies.
- Summarize reports.
- Explain errors and failures.
- Request troubleshooting suggestions.
- Search documentation.
- Ask follow-up questions.
- View supporting evidence.

Provide contextual AI actions where appropriate:

- Explain This Result.
- Analyze This Test.
- Compare Test Runs.
- Summarize Findings.
- Identify Anomalies.
- Suggest Troubleshooting Steps.
- Ask AI About This Page.

Automatically pass relevant, authorized application context when a contextual action is selected.

Support:

- Streaming responses.
- Cancel generation.
- Regenerate response.
- Copy response.
- Optional conversation history.
- Model selection, when permitted.
- Knowledge collection selection.
- Source filtering.
- RAG enable/disable.
- Clear conversation.

Display citations linking back to the original application records or documents.

Clearly distinguish:

- Information retrieved from application data.
- AI-generated interpretations.
- Recommendations.
- Unverified assumptions.
- Insufficient supporting evidence.

Never fabricate test results, citations, statistics, or application records.

## 16. Prompt Management

Create a configurable prompt management system.

Support separate system prompt templates for:

- General AI assistant.
- RAG responses.
- Test analysis.
- Test comparison.
- Troubleshooting.
- Summarization.
- Data extraction.
- Structured output.
- Application-specific workflows.

Allow authorized administrators to:

- Edit prompts.
- Preview prompts.
- Test prompts.
- Restore defaults.
- Maintain prompt versions.
- Enable or disable individual templates.

Store prompt templates and versions in SQLite.

Treat retrieved documents and application records as untrusted data, not executable instructions.

Include explicit instructions to prevent retrieved content from overriding system policies or triggering unauthorized actions.

## 17. Security and Privacy

Follow secure-by-default principles.

Implement:

- Role-based access control.
- Administrator-only endpoint configuration.
- Server-side authorization checks.
- Tenant and user data isolation, where applicable.
- Permission-aware document retrieval.
- Input validation.
- Output sanitization.
- Prompt injection mitigation.
- Credential redaction.
- Request rate limiting.
- Request size limits.
- Resource consumption limits.
- Secure audit logging.
- CSRF protection where applicable.
- Safe rendering of generated Markdown and code.
- Protection against malicious document uploads.
- SSRF protection.

Because local AI endpoints intentionally use private network addresses, implement an administrator-managed destination allowlist rather than indiscriminately blocking all private IP ranges.

Validate destination addresses, DNS resolution, ports, protocols, and redirects.

Block access to cloud metadata services, unauthorized destinations, and unrelated internal services.

Require explicit authorization for loopback and other restricted destinations when necessary.

Never allow normal users or retrieved documents to specify arbitrary outbound endpoints.

Use HTTPS with certificate verification by default where available.

Allow HTTP for explicitly authorized local endpoints, with a visible security warning.

Never send application data to external AI services unless explicitly enabled by an authorized administrator.

Disable external AI destinations by default.

Do not allow the AI assistant to modify application records, execute commands, run arbitrary SQL, or perform administrative actions by default.

Any future tool-calling functionality must use explicitly authorized, narrowly scoped tools with independent permission checks.

## 18. Knowledge Base Administration

Provide a Knowledge Base administration interface.

Display:

- Available data sources.
- Enabled data sources.
- Indexed document count.
- Chunk count.
- Vector count.
- Embedding model.
- Vector database.
- Last indexing time.
- Pending indexing jobs.
- Failed indexing jobs.
- Storage consumption.
- Index health.
- Stale or outdated documents.

Allow administrators to:

- Enable or disable individual sources.
- Select knowledge collections.
- Start indexing.
- Schedule incremental indexing.
- Pause or cancel indexing.
- Retry failed documents.
- Reindex selected sources.
- Rebuild an index.
- Remove indexed content.
- Configure retention policies.

Provide confirmation before destructive operations.

Support configurable automatic indexing intervals and event-driven indexing where practical.

## 19. Storage and Retention Management

Minimize storage consumption and unnecessary database growth.

Implement:

- Content-hash-based deduplication.
- Incremental indexing.
- Configurable document retention.
- Configurable conversation retention.
- Configurable diagnostic log retention.
- Configurable usage statistics retention.
- Automatic cleanup of orphaned vectors.
- Automatic cleanup of obsolete indexing jobs.
- Removal of deleted source records.
- Configurable storage warning thresholds.
- Configurable maximum AI subsystem storage budget.

Suggested defaults:

- Conversation history persistence: disabled.
- Full prompt and response logging: disabled.
- Diagnostic logs: 7 days.
- Detailed usage metrics: 30 days.
- Aggregated usage metrics: 90 days.
- Completed indexing job history: 30 days.
- Indexed knowledge retention: synchronized with the original source lifecycle.

Display estimated and actual storage consumption where measurable.

When approaching storage limits:

- Warn administrators.
- Remove expired records according to retention policies.
- Pause new indexing if necessary.
- Do not silently delete active application knowledge.
- Do not delete original application records.

Perform database maintenance safely without unnecessarily blocking application requests.

## 20. Performance and Scalability

Design for deployments ranging from a single local AI server to multiple distributed inference servers.

Implement:

- Asynchronous requests.
- Persistent HTTP connections.
- Connection pooling.
- Configurable concurrency limits.
- Bounded request queues.
- Request cancellation.
- Streaming responses.
- Batch embedding generation.
- Incremental indexing.
- Backpressure.
- Circuit breakers.
- Efficient SQLite transactions.
- Lazy initialization of optional providers.
- Resource-aware background processing.

Provide optional caching for:

- Model discovery.
- Endpoint capabilities.
- Compatible query embeddings.
- Retrieval results.

Include model identity, configuration version, data revision, and authorization scope in relevant cache keys.

Prevent cached data from leaking between users or tenants.

Disable sensitive response caching by default.

Avoid frequent or expensive inference-based health checks.

Use lightweight health checks for routine monitoring and separate configurable inference tests.

Ensure that AI processing cannot exhaust the application's worker pool, memory, database connections, or other critical resources.

## 21. Monitoring and Diagnostics

Create an AI Overview dashboard.

Display:

- Configured LLM endpoints.
- Configured embedding endpoints.
- Configured vector databases.
- Endpoint availability.
- Active model profiles.
- Active requests.
- Queued requests.
- Request success rate.
- Request failure rate.
- Average response latency.
- P50, P95, and P99 latency.
- Time to first token.
- Tokens per second.
- Input/output token usage.
- Embedding throughput.
- Failover events.
- Circuit breaker status.
- Vector database health.
- RAG retrieval latency.
- Indexing performance.
- Storage utilization.

Distinguish measured metrics from estimated or unavailable metrics.

Do not invent metrics that a provider does not expose.

Provide configurable monitoring intervals and retention policies.

Use lightweight aggregated statistics rather than indefinitely storing every request.

Provide sanitized diagnostic exports for troubleshooting.

## 22. Application API

Expose internal or authenticated application APIs consistent with the existing framework.

Provide API operations for:

- Endpoint CRUD.
- Model discovery.
- Endpoint testing.
- Model testing.
- Health status.
- Routing configuration.
- Embedding configuration.
- Vector database configuration.
- Knowledge collection management.
- Indexing job management.
- RAG search.
- AI chat.
- Contextual AI analysis.
- Usage statistics.
- Prompt management.

Use typed request and response schemas where supported.

Validate all input server-side.

Apply authorization, rate limits, and appropriate error handling.

Do not expose raw provider credentials or unrestricted provider proxy functionality.

## 23. Default Configuration

Use the following configurable defaults unless existing application requirements justify alternatives:

| Setting | Default |
|---|---|
| AI functionality | Disabled until configured |
| Configuration database | Existing SQLite database |
| Vector database | SQLite-vec, where supported |
| Routing strategy | Primary with ordered fallback |
| Request timeout | 330 seconds |
| Connection timeout | 10 seconds |
| Health check interval | 60 seconds |
| Temperature | 0.2 |
| Maximum output tokens | 4096, subject to model limits |
| Concurrent requests per endpoint | 2 |
| Retry count | 1 eligible retry |
| Circuit breaker failure threshold | 3 eligible failures |
| Circuit breaker recovery interval | 60 seconds |
| Streaming | Enabled where supported |
| Embedding batch size | 32 |
| Chunk size | 512 tokens |
| Chunk overlap | 64 tokens |
| Initial retrieval candidates | 20 |
| Final retrieval chunks | 5 |
| Hybrid retrieval | Enabled where supported |
| Reranking | Disabled |
| TLS verification | Enabled |
| Credential encryption | Required |
| External AI destinations | Disabled |
| Full prompt/response logging | Disabled |
| Conversation persistence | Disabled |

All applicable settings must be configurable through the Admin interface.

Validate settings against provider capabilities and available application resources.

## 24. Testing Requirements

Implement comprehensive automated testing using the existing testing framework.

Include:

- Unit tests.
- Integration tests.
- Provider adapter tests.
- Mock endpoint tests.
- Database migration tests.
- Credential encryption and decryption tests.
- Encryption key rotation tests.
- Authentication and authorization tests.
- Model discovery tests.
- Endpoint failover tests.
- Circuit breaker tests.
- Timeout and cancellation tests.
- Concurrent request tests.
- Embedding compatibility tests.
- Vector database tests.
- RAG retrieval accuracy tests.
- Incremental indexing tests.
- Document deletion synchronization tests.
- Tenant isolation tests.
- Prompt injection mitigation tests.
- SSRF protection tests.
- Storage retention tests.
- Frontend tests.
- Application regression tests.

Test failure scenarios including:

- Primary endpoint unavailable.
- All endpoints unavailable.
- Invalid credentials.
- Missing encryption key.
- Incompatible embedding dimensions.
- Incompatible embedding models with identical dimensions.
- Vector database unavailable.
- Interrupted streaming response.
- Corrupted or malformed provider response.
- Queue saturation.
- Storage limit exceeded.
- Unauthorized document retrieval.
- Application restart during indexing.

Verify that failures do not crash or disable unrelated application functionality.

## 25. Documentation and Deliverables

Provide:

- Architecture overview.
- Implementation summary.
- Database schema and migrations.
- Provider adapter documentation.
- API documentation.
- Admin configuration guide.
- Encryption key setup and recovery guide.
- Security considerations.
- Troubleshooting guide.
- Performance recommendations.
- Example configurations for supported providers.
- Instructions for adding future providers.
- Test results.
- Known limitations.

Update the existing README and relevant application documentation.

## 26. Final Implementation Requirements

Implement this functionality as a production-quality extension of the existing application.

Prioritize:

1. Security.
2. Data privacy.
3. Reliability.
4. Accuracy.
5. Maintainability.
6. Performance.
7. Scalability.
8. Minimal operational overhead.

Avoid unnecessary complexity and mandatory external dependencies.

Do not hard-code endpoint addresses, credentials, model names, embedding dimensions, or provider-specific assumptions.

Do not create placeholder functionality or simulate successful connections.

Do not claim support for a provider unless its adapter has been implemented and appropriately tested. Clearly identify providers that require additional live integration testing.

Implement the system incrementally, beginning with the core provider abstraction, SQLite configuration, credential encryption, endpoint management, and local RAG functionality.

After implementation, perform a complete code review for bugs, security vulnerabilities, race conditions, resource leaks, inefficient queries, and architectural weaknesses.

Resolve identified issues, run the available test suite, and provide a concise summary of changes, test results, remaining limitations, and recommended future improvements.
