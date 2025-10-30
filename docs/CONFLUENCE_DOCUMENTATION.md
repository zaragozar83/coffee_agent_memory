# AIDaaS Agent Memory - Complete System Documentation

---

## Table of Contents
1. [System Overview](#system-overview)
2. [Architecture](#architecture)
3. [Key Concepts](#key-concepts)
4. [Database Structure](#database-structure)
5. [Use Cases & Flow Diagrams](#use-cases--flow-diagrams)
6. [API Reference](#api-reference)
7. [Configuration](#configuration)
8. [Deployment](#deployment)

---

## System Overview

### What is AIDaaS Agent Memory?

The **AIDaaS Agent Memory** service is a core component of the AI Data-as-a-Service ecosystem that provides **Long-Term Memory (LTM)** and **Short-Term Memory (STM)** capabilities for AI agents and applications. It offers both REST API endpoints and a Python SDK to manage, store, and query agent memory.

### Key Features

- **Dual Memory System**:
  - Short-Term Memory (STM) using Redis for fast, temporary storage
  - Long-Term Memory (LTM) using PostgreSQL with pgvector for persistent, searchable storage

- **Multi-Tenant Architecture**: Complete isolation between clients with dedicated table-per-client storage

- **Intelligent Memory Processing**:
  - Automatic summarization when conversation crosses configurable thresholds
  - Semantic search using vector embeddings
  - Langmem-powered memory extraction

- **Hierarchical Scoping**: 4-level key hierarchy (client → agent → user → session)

---

## Architecture

### High-Level Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                     Client Applications                      │
└───────────────────────────┬─────────────────────────────────┘
                            │ REST API (HTTP/JSON)
                            ▼
┌─────────────────────────────────────────────────────────────┐
│                    FastAPI Application                       │
│  ┌──────────────────────────────────────────────────────┐  │
│  │            API Layer (Controllers)                    │  │
│  │  - Health, Session, STM Controller, LTM Controller   │  │
│  └──────────────┬───────────────────────┬────────────────┘  │
│                 │                       │                   │
│  ┌──────────────▼──────────┐ ┌─────────▼─────────────────┐ │
│  │  Application Services   │ │  Application Services     │ │
│  │  STM Memory Service     │ │  LTM Memory Service       │ │
│  └──────────────┬──────────┘ └─────────┬─────────────────┘ │
│                 │                       │                   │
│  ┌──────────────▼──────────┐ ┌─────────▼─────────────────┐ │
│  │     Domain Layer        │ │     Domain Layer          │ │
│  │  - Redis Client         │ │  - Memory Manager         │ │
│  │  - Chat History         │ │  - LTM Repository         │ │
│  │  - Summarization        │ │  - Langmem Integration    │ │
│  └──────────────┬──────────┘ └─────────┬─────────────────┘ │
└─────────────────┼────────────────────────┼──────────────────┘
                  │                        │
         ┌────────▼────────┐      ┌───────▼────────┐
         │  Redis          │      │  PostgreSQL    │
         │  (STM Storage)  │      │  + pgvector    │
         │                 │      │  (LTM Storage) │
         └─────────────────┘      └────────────────┘
                  │                        │
         ┌────────▼────────┐      ┌───────▼────────┐
         │  Session Data   │      │  Client Tables │
         │  Chat History   │      │  Memory Records│
         │  TTL: 3600s     │      │  Embeddings    │
         └─────────────────┘      └────────────────┘
```

### Technology Stack

| Component | Technology | Purpose |
|-----------|-----------|---------|
| API Framework | FastAPI | REST API endpoints with auto-documentation |
| STM Storage | Redis | Fast, temporary memory with TTL |
| LTM Storage | PostgreSQL + pgvector | Persistent vector storage for semantic search |
| Memory Extraction | Langmem | Intelligent memory extraction from conversations |
| LLM Integration | LangChain + OpenAI | Summarization and embeddings |
| Language | Python 3.8+ | Application runtime |

### Design Patterns

1. **Domain-Driven Design (DDD)**: Clean separation between API, Application, and Domain layers
2. **Service Layer Pattern**: Business logic encapsulated in service classes
3. **Repository Pattern**: Data access abstraction in repository layer
4. **Singleton Pattern**: Global memory manager and service instances
5. **Facade Pattern**: Simplified interfaces for complex subsystems

---

## Key Concepts

### Memory Hierarchy

The system uses a 4-level hierarchical key structure for complete multi-tenant isolation:

```
┌──────────────────┐
│   Client ID      │  ← Partition key (top-level tenant)
└────────┬─────────┘
         │
    ┌────▼─────────┐
    │   Agent ID   │  ← Specific agent within client
    └────┬─────────┘
         │
    ┌────▼─────────┐
    │   User ID    │  ← Individual user
    └────┬─────────┘
         │
    ┌────▼─────────┐
    │  Session ID  │  ← Specific conversation session
    └──────────────┘
```

### Short-Term Memory (STM)

**Purpose**: Fast, temporary storage for active conversations

**Characteristics**:
- Stored in Redis
- TTL-based expiration (default: 3600 seconds)
- Automatic summarization when crossing batch size thresholds
- Session-based isolation

**Use Cases**:
- Active conversation context
- Chat history for ongoing sessions
- Temporary context that doesn't need long-term persistence

### Long-Term Memory (LTM)

**Purpose**: Persistent, searchable memory storage

**Characteristics**:
- Stored in PostgreSQL with pgvector extension
- One table per client_id for complete isolation
- Vector embeddings for semantic search
- Metadata tracking and filtering
- Langmem-powered memory extraction

**Use Cases**:
- Persistent facts about users
- Long-term preferences and context
- Searchable knowledge base
- Cross-session memory

---

## Database Structure

### PostgreSQL (Long-Term Memory)

#### Schema Design

Each client gets a dedicated table within a shared schema. The schema name is configurable via `MEMORY_SCHEMA` environment variable (e.g., `agent_memory_dev`).

#### Table Structure: `{schema}.{client_id}_memories`

```sql
CREATE TABLE agent_memory_dev.client_123_memories (
    id           UUID PRIMARY KEY,
    client_id    TEXT NOT NULL,
    user_id      TEXT,
    agent_id     TEXT,
    run_id       TEXT,
    memory       TEXT NOT NULL,
    embedding    vector(1536) NOT NULL,  -- Dimension depends on model
    metadata     JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at   TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at   TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
```

#### Visual Table Structure

```
┌─────────────────────────────────────────────────────────────────┐
│           client_123_memories (PostgreSQL Table)                │
├──────────────┬──────────────┬─────────────────────────────────┤
│ Column       │ Type         │ Description                      │
├──────────────┼──────────────┼─────────────────────────────────┤
│ id           │ UUID         │ Primary key (auto-generated)     │
│ client_id    │ TEXT         │ Client identifier                │
│ user_id      │ TEXT         │ User identifier                  │
│ agent_id     │ TEXT         │ Agent identifier                 │
│ run_id       │ TEXT         │ Run/conversation identifier      │
│ memory       │ TEXT         │ Memory content (human-readable)  │
│ embedding    │ vector(1536) │ Vector embedding for search      │
│ metadata     │ JSONB        │ Additional metadata (flexible)   │
│ created_at   │ TIMESTAMPTZ  │ Creation timestamp               │
│ updated_at   │ TIMESTAMPTZ  │ Last update timestamp            │
└──────────────┴──────────────┴─────────────────────────────────┘
```

#### Indexes

```sql
-- Metadata GIN index for fast JSON queries
CREATE INDEX client_123_memories_metadata_idx
    ON agent_memory_dev.client_123_memories
    USING GIN (metadata);

-- B-tree index on agent_id for filtering
CREATE INDEX client_123_memories_agent_idx
    ON agent_memory_dev.client_123_memories (agent_id);

-- B-tree index on user_id for filtering
CREATE INDEX client_123_memories_user_idx
    ON agent_memory_dev.client_123_memories (user_id);

-- Optional: HNSW index for faster vector similarity (requires pgvector >= 0.5.1)
CREATE INDEX client_123_memories_embedding_idx
    ON agent_memory_dev.client_123_memories
    USING hnsw (embedding vector_l2_ops);
```

### Redis (Short-Term Memory)

#### Key Patterns

```
# Session metadata
session:{application_id}:{agent_id}:{user_id}:{session_id}

# Chat history
memory:{application_id}:{agent_id}:{user_id}:{session_id}
```

#### Session Data Structure (Hash)

```json
{
  "session_id": "abc123def456",
  "application_id": "app1",
  "agent_id": "agent1",
  "user_id": "user123",
  "created_at": "2025-10-30T12:00:00Z",
  "status": "active"
}
```

#### Chat History Structure (JSON String)

```json
[
  {
    "type": "user",
    "content": "Hello, can you help me?",
    "additional_kwargs": {}
  },
  {
    "type": "ai",
    "content": "Of course! I'd be happy to help.",
    "tool_calls": [],
    "additional_kwargs": {}
  },
  {
    "type": "system",
    "content": "Summary: User greeted and agent responded positively..."
  }
]
```

#### Visual Redis Structure

```
┌──────────────────────────────────────────────────────────────┐
│                     Redis Key Space                          │
├──────────────────────────────────────────────────────────────┤
│                                                              │
│  session:app1:agent1:user123:abc123 ───► Hash               │
│     ├─ session_id: "abc123"                                 │
│     ├─ application_id: "app1"                               │
│     ├─ agent_id: "agent1"                                   │
│     ├─ user_id: "user123"                                   │
│     ├─ created_at: "2025-10-30T12:00:00Z"                   │
│     └─ status: "active"                                     │
│     └─ TTL: 3600 seconds                                    │
│                                                              │
│  memory:app1:agent1:user123:abc123 ───► JSON String         │
│     └─ [array of messages]                                  │
│     └─ TTL: 3600 seconds                                    │
│                                                              │
└──────────────────────────────────────────────────────────────┘
```

---

## Use Cases & Flow Diagrams

### 1. Session Management

#### Use Case 1.1: Create Session

**Description**: Create a new conversation session for a user

```mermaid
sequenceDiagram
    participant Client
    participant API as /api/v1/session
    participant Redis

    Client->>API: POST /session<br/>{application_id, agent_id, user_id}
    API->>API: Generate session_id (UUID)
    API->>Redis: Create session hash
    API->>Redis: Set TTL (3600s)
    Redis-->>API: Success
    API-->>Client: 201 Created<br/>{session_id, status, created_at}
```

**Request**:
```json
{
  "application_id": "app1",
  "agent_id": "agent1",
  "user_id": "user123"
}
```

**Response**:
```json
{
  "data": {
    "session_id": "abc123def456",
    "status": "active",
    "created_at": "2025-10-30T12:00:00Z"
  },
  "message": "Session abc123def456 created successfully for user user123"
}
```

---

#### Use Case 1.2: List Sessions

**Description**: Retrieve all active sessions for a user

```mermaid
sequenceDiagram
    participant Client
    participant API as /api/v1/sessions
    participant Redis

    Client->>API: GET /sessions?application_id=app1&agent_id=agent1&user_id=user123
    API->>Redis: KEYS session:app1:agent1:user123:*
    Redis-->>API: [session keys]
    API->>API: Extract session_ids
    API-->>Client: 200 OK<br/>{sessions: [...]}
```

---

#### Use Case 1.3: End Session

**Description**: Terminate a session and clean up resources

```mermaid
sequenceDiagram
    participant Client
    participant API as /api/v1/session/end
    participant Redis

    Client->>API: DELETE /session/end<br/>{application_id, agent_id, user_id, session_id}
    API->>Redis: Check if session exists
    alt Session exists
        API->>Redis: DELETE session key
        API->>Redis: DELETE memory key
        Redis-->>API: Success
        API-->>Client: 200 OK<br/>{status: "ended"}
    else Session not found
        API-->>Client: 404 Not Found
    end
```

---

### 2. Short-Term Memory (STM) Operations

#### Use Case 2.1: Add Messages with Auto-Summarization

**Description**: Add messages to conversation with automatic summarization when crossing batch boundaries

```mermaid
sequenceDiagram
    participant Client
    participant API as /api/v1/stm/memory
    participant Service as STM Service
    participant Redis
    participant LLM as OpenAI LLM

    Client->>API: POST /stm/memory<br/>{messages[], session info}
    API->>Service: add_messages()
    Service->>Redis: Get current message count
    Redis-->>Service: count_before = 9
    Service->>Redis: Add new messages
    Redis-->>Service: count_after = 11

    alt Batch boundary crossed (11 > 10)
        Service->>Service: Trigger summarization
        Service->>Redis: Load all messages
        Redis-->>Service: messages[]
        Service->>LLM: Summarize conversation
        LLM-->>Service: summary text
        Service->>Redis: Clear messages
        Service->>Redis: Store summary as SystemMessage
        Service->>Redis: Store recent messages
    end

    Service-->>API: Success
    API-->>Client: 200 OK
```

**Boundary Crossing Logic**:
```
MEMORY_BATCH_SIZE = 10

batch_before = count_before // MEMORY_BATCH_SIZE  = 9 // 10 = 0
batch_after = count_after // MEMORY_BATCH_SIZE    = 11 // 10 = 1

if batch_after > batch_before:
    trigger_summarization()
```

---

#### Use Case 2.2: Retrieve Memory

**Description**: Get all messages and summaries for a session

```mermaid
sequenceDiagram
    participant Client
    participant API as /api/v1/stm/memory
    participant Service as STM Service
    participant Redis

    Client->>API: GET /stm/memory?application_id=app1&...
    API->>Service: get_memory()
    Service->>Redis: Load chat history
    Redis-->>Service: messages[]
    Service-->>API: messages (including summaries)
    API-->>Client: 200 OK<br/>{messages: [...]}
```

---

#### Use Case 2.3: Manual Summarization

**Description**: Manually trigger conversation summarization

```mermaid
sequenceDiagram
    participant Client
    participant API as /api/v1/stm/memory/summarize
    participant Service as STM Service
    participant Redis
    participant LLM

    Client->>API: POST /stm/memory/summarize
    API->>Service: manual_summarize()
    Service->>Redis: Load messages
    Redis-->>Service: messages[]
    Service->>LLM: Generate summary
    LLM-->>Service: summary
    Service->>Redis: Replace with summary
    Service-->>API: Success
    API-->>Client: 200 OK
```

---

#### Use Case 2.4: Delete Memory

**Description**: Clear all memory for a session

```mermaid
sequenceDiagram
    participant Client
    participant API as /api/v1/stm/memory
    participant Service as STM Service
    participant Redis

    Client->>API: DELETE /stm/memory?session_id=...
    API->>Service: delete_memory()
    Service->>Redis: DELETE memory key
    Redis-->>Service: Success
    Service-->>API: Success
    API-->>Client: 200 OK
```

---

### 3. Long-Term Memory (LTM) Operations

#### Use Case 3.1: Configure Client

**Description**: Configure LTM for a client and provision dedicated table

```mermaid
sequenceDiagram
    participant Client
    participant API as /api/v1/ltm/configure
    participant Service as LTM Service
    participant Manager as Memory Manager
    participant Repo as LTM Repository
    participant DB as PostgreSQL

    Client->>API: POST /ltm/configure<br/>{client_id, api_key, models}
    API->>Service: configure()
    Service->>Manager: check_client_exists(client_id)
    Manager->>Repo: client_store_exists()
    Repo->>DB: Check if table exists
    DB-->>Repo: false

    alt Table doesn't exist
        Repo->>DB: CREATE TABLE {client_id}_memories
        Repo->>DB: CREATE INDEXES
        DB-->>Repo: Table created
    end

    Manager->>Manager: Cache ClientConfig
    Service-->>API: {table_created: true}
    API-->>Client: 200 OK
```

---

#### Use Case 3.2: Add Memories

**Description**: Extract and store memories from conversation messages

```mermaid
sequenceDiagram
    participant Client
    participant API as /api/v1/ltm/memories
    participant Service as LTM Service
    participant Session as LangMemClientSession
    participant Langmem
    participant Embedder as OpenAI Embeddings
    participant DB as PostgreSQL

    Client->>API: POST /ltm/memories<br/>X-Client-ID: client123<br/>{messages, user_id, metadata}
    API->>Service: add_memory()
    Service->>Session: _require_session()

    Service->>Langmem: invoke({messages})

    alt Langmem returns memories
        Langmem-->>Service: [extracted memories]
    else Langmem returns empty
        Service->>Service: Fallback to raw content<br/>metadata.extraction_method = "fallback"
    end

    Service->>Embedder: embed_documents(contents)

    alt Embedding succeeds
        Embedder-->>Service: [vectors]
    else Embedding fails
        Service->>Service: Use zero-vector<br/>metadata.embedding_status = error
    end

    Service->>DB: INSERT INTO {client}_memories
    DB-->>Service: Records inserted
    Service-->>API: {results: [...]}
    API-->>Client: 200 OK
```

**Langmem Extraction Flow**:
```
Input Messages → Langmem → Extracted Memories
     ↓ (if empty)
Raw Message Content → Fallback Memory
     ↓
Generate Embeddings
     ↓
Store in PostgreSQL
```

---

#### Use Case 3.3: Semantic Search

**Description**: Search memories using natural language queries with vector similarity

```mermaid
sequenceDiagram
    participant Client
    participant API as /api/v1/ltm/search
    participant Service as LTM Service
    participant Session as LangMemClientSession
    participant Embedder
    participant DB as PostgreSQL

    Client->>API: POST /ltm/search<br/>{query, user_id, limit}
    API->>Service: search_memories()
    Service->>Session: search_memories()
    Session->>Embedder: embed_query(query)
    Embedder-->>Session: query_vector

    Session->>DB: SELECT ... WHERE user_id = %s<br/>ORDER BY embedding <=> query_vector<br/>LIMIT 10
    Note over DB: Uses pgvector cosine distance
    DB-->>Session: [ranked results with distances]

    Session->>Session: Convert distance to score<br/>score = 1 / (1 + distance)
    Session-->>Service: [memories with scores]
    Service-->>API: {results: [...]}
    API-->>Client: 200 OK
```

**Vector Search Calculation**:
```
Query: "sports and exercise"
    ↓
Generate embedding: [0.234, -0.567, 0.891, ...]
    ↓
PostgreSQL pgvector query:
    embedding <=> query_vector (cosine distance)
    ↓
Results ranked by similarity:
    1. "I love playing basketball" (distance: 0.12, score: 0.893)
    2. "Gym membership expires soon" (distance: 0.25, score: 0.800)
    3. "Weekend hiking plans" (distance: 0.42, score: 0.704)
```

---

#### Use Case 3.4: Get All Memories

**Description**: Retrieve all memories with optional filtering

```mermaid
sequenceDiagram
    participant Client
    participant API as /api/v1/ltm/memories
    participant Service as LTM Service
    participant Session
    participant DB

    Client->>API: GET /ltm/memories?user_id=user123&agent_id=agent1
    API->>Service: get_all_memories()
    Service->>Session: list_memories()
    Session->>DB: SELECT * WHERE user_id='user123'<br/>AND agent_id='agent1'<br/>ORDER BY created_at DESC
    DB-->>Session: [memory records]
    Session-->>Service: [records]
    Service-->>API: {results: [...]}
    API-->>Client: 200 OK
```

---

#### Use Case 3.5: Update Memory

**Description**: Update existing memory content and re-generate embedding

```mermaid
sequenceDiagram
    participant Client
    participant API as /api/v1/ltm/memories/{id}
    participant Service
    participant Session
    participant Embedder
    participant DB

    Client->>API: PUT /ltm/memories/{memory_id}<br/>{updated_memory}
    API->>Service: update_memory()
    Service->>Session: update_memory()
    Session->>Embedder: embed_query(new_content)
    Embedder-->>Session: new_vector
    Session->>DB: UPDATE ... SET memory=, embedding=, updated_at=NOW()
    DB-->>Session: Success
    Session-->>Service: True
    Service-->>API: {result: "Memory updated"}
    API-->>Client: 200 OK
```

---

#### Use Case 3.6: Delete Memory

**Description**: Remove a specific memory by ID

```mermaid
sequenceDiagram
    participant Client
    participant API
    participant Service
    participant Session
    participant DB

    Client->>API: DELETE /ltm/memories/{memory_id}
    API->>Service: delete_memory()
    Service->>Session: delete_memory()
    Session->>DB: DELETE FROM ... WHERE id='{memory_id}'
    DB-->>Session: rowcount > 0
    Session-->>Service: True
    Service-->>API: {result: "Memory deleted"}
    API-->>Client: 200 OK
```

---

#### Use Case 3.7: Reset Client Memory

**Description**: Delete all memories for a client

```mermaid
sequenceDiagram
    participant Client
    participant API as /api/v1/ltm/reset
    participant Service
    participant Session
    participant DB

    Client->>API: POST /ltm/reset
    API->>Service: reset_memory()
    Service->>Session: reset()
    Session->>DB: TRUNCATE TABLE {client}_memories
    DB-->>Session: Success
    Session-->>Service: Success
    Service-->>API: {result: "All memories reset"}
    API-->>Client: 200 OK
```

---

### 4. Complete User Journey

#### Use Case 4.1: Full Conversation Flow

```mermaid
sequenceDiagram
    participant User as End User
    participant App as Client Application
    participant Session as Session API
    participant STM as STM API
    participant LTM as LTM API

    Note over User,LTM: 1. Session Creation
    User->>App: Start conversation
    App->>Session: POST /session (create)
    Session-->>App: session_id

    Note over User,LTM: 2. Configure LTM (first time only)
    App->>LTM: POST /ltm/configure
    LTM-->>App: Configuration confirmed

    Note over User,LTM: 3. Conversation Loop
    loop Each message
        User->>App: Send message
        App->>STM: POST /stm/memory (add message)
        Note over STM: Auto-summarize if threshold crossed
        STM-->>App: Success

        App->>STM: GET /stm/memory (get context)
        STM-->>App: Full conversation history

        App->>App: Generate AI response
        App->>STM: POST /stm/memory (add AI response)
    end

    Note over User,LTM: 4. Extract Important Memories
    App->>LTM: POST /ltm/memories (conversation)
    LTM-->>App: Extracted memories stored

    Note over User,LTM: 5. Future Conversations
    User->>App: New conversation (days later)
    App->>LTM: POST /ltm/search (query context)
    LTM-->>App: Relevant past memories
    App->>App: Use memories in context

    Note over User,LTM: 6. Session Cleanup
    User->>App: End conversation
    App->>Session: DELETE /session/end
    Session-->>App: Session ended
```

---

## API Reference

### Base URL

```
http://localhost:8000/api/v1
```

### Authentication

Currently, no authentication is implemented. API keys are configured per-client for LTM operations.

---

### Session Endpoints

#### Create Session
```http
POST /api/v1/session
Content-Type: application/json

{
  "application_id": "app1",
  "agent_id": "agent1",
  "user_id": "user123"
}

Response: 201 Created
{
  "data": {
    "session_id": "abc123...",
    "status": "active",
    "created_at": "2025-10-30T12:00:00Z"
  },
  "message": "Session created successfully"
}
```

#### List Sessions
```http
GET /api/v1/sessions?application_id=app1&agent_id=agent1&user_id=user123

Response: 200 OK
{
  "data": {
    "sessions": ["abc123...", "def456..."]
  },
  "message": "Sessions retrieved successfully"
}
```

#### End Session
```http
DELETE /api/v1/session/end
Content-Type: application/json

{
  "application_id": "app1",
  "agent_id": "agent1",
  "user_id": "user123",
  "session_id": "abc123..."
}

Response: 200 OK
{
  "data": {
    "status": "ended"
  },
  "message": "Session ended successfully"
}
```

---

### Short-Term Memory (STM) Endpoints

#### Add Messages
```http
POST /api/v1/stm/memory
Content-Type: application/json

{
  "application_id": "app1",
  "agent_id": "agent1",
  "user_id": "user123",
  "session_id": "abc123...",
  "messages": [
    {
      "role": "user",
      "content": "Hello, how are you?",
      "additional_kwargs": {
        "timestamp": "2025-10-30T12:00:00Z"
      }
    },
    {
      "role": "ai",
      "content": "I'm doing great! How can I help?",
      "tool_calls": [],
      "additional_kwargs": {}
    }
  ]
}

Response: 200 OK
{
  "message": "Messages added successfully"
}
```

#### Get Memory
```http
GET /api/v1/stm/memory?application_id=app1&agent_id=agent1&user_id=user123&session_id=abc123

Response: 200 OK
{
  "data": {
    "messages": [
      {
        "type": "system",
        "content": "Summary: ..."
      },
      {
        "type": "user",
        "content": "Hello, how are you?"
      },
      {
        "type": "ai",
        "content": "I'm doing great!"
      }
    ]
  }
}
```

#### Summarize Memory
```http
POST /api/v1/stm/memory/summarize
Content-Type: application/json

{
  "application_id": "app1",
  "agent_id": "agent1",
  "user_id": "user123",
  "session_id": "abc123..."
}

Response: 200 OK
{
  "message": "Memory summarized successfully"
}
```

#### Delete Memory
```http
DELETE /api/v1/stm/memory?application_id=app1&agent_id=agent1&user_id=user123&session_id=abc123

Response: 200 OK
{
  "message": "Memory deleted successfully"
}
```

---

### Long-Term Memory (LTM) Endpoints

#### Configure Client
```http
POST /api/v1/ltm/configure
Content-Type: application/json

{
  "client_id": "client123",
  "api_key": "sk-...",
  "llm_model": "gpt-oss-20b",
  "embedder_model": "bge-m3"
}

Response: 200 OK
{
  "message": "Configuration set successfully",
  "client_id": "client123",
  "table_created": true
}
```

#### Add Memories
```http
POST /api/v1/ltm/memories
X-Client-ID: client123
Content-Type: application/json

{
  "messages": [
    {"role": "user", "content": "I love basketball"},
    {"role": "ai", "content": "That's great exercise!"}
  ],
  "user_id": "user123",
  "agent_id": "agent1",
  "metadata": {
    "source": "conversation",
    "importance": "high"
  }
}

Response: 200 OK
{
  "results": [
    {
      "id": "uuid-123...",
      "content": "User enjoys playing basketball",
      "metadata": {
        "extraction_method": "langmem",
        "user_id": "user123",
        ...
      }
    }
  ]
}
```

#### Search Memories
```http
POST /api/v1/ltm/search
X-Client-ID: client123
Content-Type: application/json

{
  "query": "sports and hobbies",
  "user_id": "user123",
  "limit": 10
}

Response: 200 OK
{
  "results": [
    {
      "id": "uuid-123...",
      "content": "User enjoys playing basketball",
      "score": 0.893,
      "metadata": {...}
    }
  ]
}
```

#### Get All Memories
```http
GET /api/v1/ltm/memories?user_id=user123&agent_id=agent1
X-Client-ID: client123

Response: 200 OK
{
  "results": [
    {
      "id": "uuid-123...",
      "content": "...",
      "metadata": {...}
    }
  ]
}
```

#### Get Specific Memory
```http
GET /api/v1/ltm/memories/{memory_id}
X-Client-ID: client123

Response: 200 OK
{
  "result": {
    "id": "uuid-123...",
    "content": "...",
    "metadata": {...}
  }
}
```

#### Update Memory
```http
PUT /api/v1/ltm/memories/{memory_id}
X-Client-ID: client123
Content-Type: application/json

{
  "updated_memory": "Updated memory content"
}

Response: 200 OK
{
  "result": "Memory updated successfully"
}
```

#### Delete Memory
```http
DELETE /api/v1/ltm/memories/{memory_id}
X-Client-ID: client123

Response: 200 OK
{
  "result": "Memory deleted successfully"
}
```

#### Reset Memories
```http
POST /api/v1/ltm/reset
X-Client-ID: client123

Response: 200 OK
{
  "result": "All memories reset"
}
```

---

### Health Endpoint

```http
GET /api/v1/health

Response: 200 OK
{
  "status": "healthy"
}
```

---

## Configuration

### Environment Variables

#### API Configuration
```bash
API_HOST=127.0.0.1          # API server host
API_PORT=8000               # API server port
API_RELOAD=True             # Hot reload for development
LOG_LEVEL=INFO              # Logging level (DEBUG, INFO, WARNING, ERROR)
```

#### Redis Configuration (STM)
```bash
REDIS_URL=redis://localhost:6379/0           # Redis connection URL
REDIS_TTL=3600                               # Time-to-live in seconds
REDIS_SSL_CERT_REQS=required                 # SSL certificate requirements
REDIS_SSL_CHECK_HOSTNAME=true                # Verify SSL hostname
```

#### PostgreSQL Configuration (LTM)
```bash
MEMORY_SCHEMA=agent_memory_dev               # PostgreSQL schema name
POSTGRES_HOST=localhost                      # PostgreSQL host
POSTGRES_PORT=5432                           # PostgreSQL port
POSTGRES_DB=pgvector                         # Database name
POSTGRES_USER=agentmemoryrw                  # Database user
POSTGRES_PASSWORD=password                   # Database password
```

#### LLM Configuration
```bash
API_KEY=sk-...                               # OpenAI/Dell API key
API_URL=https://genai-api-dev.dell.com/v1    # LLM API base URL
LLM_MODEL=gpt-oss-20b                        # Model for summarization
LLM_BASE_URL=https://genai-api-dev.dell.com/v1
LLM_TEMPERATURE=0                            # Temperature for LLM
LLM_MAX_TOKENS=1000                          # Max tokens for LLM
```

#### Embedding Configuration
```bash
EMBEDDING_MODEL=bge-m3                       # Embedding model name
EMBEDDER_BASE_URL=https://genai-api-dev.dell.com/v1
```

#### Memory Configuration
```bash
MEMORY_BATCH_SIZE=10                         # Messages before auto-summarization
```

#### Optional: TLS Configuration
```bash
TLS_CA_BUNDLE=/etc/ssl/certs/ca-certificates.crt  # Custom CA bundle
```

---

## Deployment

### Local Development

#### 1. Prerequisites
```bash
# Python 3.8+
python3 --version

# Redis
redis-cli ping

# PostgreSQL with pgvector
psql --version
```

#### 2. Setup
```bash
# Create virtual environment
python3 -m venv venv
source venv/bin/activate  # Linux/Mac
# venv\Scripts\activate   # Windows

# Install dependencies
pip install -r requirements.txt

# Configure environment
cp .env.example .env
# Edit .env with your configuration
```

#### 3. Run Service
```bash
# Using make
make run

# Or directly
python3 main.py
```

#### 4. Access Documentation
- Swagger UI: http://localhost:8000/docs
- ReDoc: http://localhost:8000/redoc

---

### Docker Deployment

#### Docker Compose
```yaml
version: '3.8'

services:
  api:
    build: .
    ports:
      - "8000:8000"
    environment:
      - REDIS_URL=redis://redis:6379/0
      - POSTGRES_HOST=db
      - POSTGRES_PORT=5432
    depends_on:
      - redis
      - db

  redis:
    image: redis:latest
    ports:
      - "6379:6379"

  db:
    image: pgvector/pgvector:pg16
    environment:
      POSTGRES_DB: pgvector
      POSTGRES_USER: agentmemoryrw
      POSTGRES_PASSWORD: password
    ports:
      - "5432:5432"
```

#### Run with Docker Compose
```bash
docker compose up -d
```

---

### Kubernetes Deployment

#### ConfigMap
```yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: agent-memory-config
data:
  API_HOST: "0.0.0.0"
  API_PORT: "8000"
  MEMORY_SCHEMA: "agent_memory_prod"
  REDIS_URL: "redis://redis-service:6379/0"
```

#### Deployment
```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: agent-memory
spec:
  replicas: 3
  selector:
    matchLabels:
      app: agent-memory
  template:
    metadata:
      labels:
        app: agent-memory
    spec:
      containers:
      - name: api
        image: agent-memory:latest
        ports:
        - containerPort: 8000
        envFrom:
        - configMapRef:
            name: agent-memory-config
        - secretRef:
            name: agent-memory-secrets
```

#### Service
```yaml
apiVersion: v1
kind: Service
metadata:
  name: agent-memory-service
spec:
  selector:
    app: agent-memory
  ports:
  - port: 8000
    targetPort: 8000
  type: LoadBalancer
```

---

## Monitoring & Observability

### Health Checks
```bash
# Service health
curl http://localhost:8000/api/v1/health

# Redis connectivity
redis-cli ping

# PostgreSQL connectivity
psql -h localhost -U agentmemoryrw -d pgvector -c "SELECT 1"
```

### Logging

Structured logging is configured in `src/core/logging.py`:

```python
LOG_LEVEL=DEBUG  # Maximum verbosity
LOG_LEVEL=INFO   # Normal operations
LOG_LEVEL=WARNING  # Warnings only
LOG_LEVEL=ERROR  # Errors only
```

### Metrics to Monitor

| Metric | Description | Alert Threshold |
|--------|-------------|----------------|
| API Response Time | Request latency | > 2 seconds |
| Redis Memory Usage | Memory consumption | > 80% |
| PostgreSQL Connection Pool | Active connections | > 80% of max |
| Session Count | Active sessions | Monitor trends |
| Memory Table Size | Per-client table rows | Monitor growth |
| Summarization Frequency | STM auto-summarizations | Unexpected spikes |
| LLM API Errors | Failed LLM calls | > 5% error rate |
| Embedding API Errors | Failed embedding calls | > 5% error rate |

---

## Troubleshooting

### Common Issues

#### 1. Redis Connection Failed
```bash
# Check Redis is running
redis-cli ping

# Check connection URL
echo $REDIS_URL

# Test connection
python3 -c "import redis; r=redis.from_url('redis://localhost:6379/0'); print(r.ping())"
```

#### 2. PostgreSQL Connection Failed
```bash
# Check PostgreSQL is running
pg_isready -h localhost -p 5432

# Check pgvector extension
psql -h localhost -U agentmemoryrw -d pgvector -c "SELECT * FROM pg_extension WHERE extname='vector'"
```

#### 3. LLM API Errors
```bash
# Check API key
echo $API_KEY | cut -c1-10

# Test API connectivity
curl -H "Authorization: Bearer $API_KEY" $API_URL/models
```

#### 4. Memory Table Not Created
```bash
# Check schema exists
psql -h localhost -U agentmemoryrw -d pgvector -c "\dn"

# Manually create if needed
psql -h localhost -U agentmemoryrw -d pgvector -c "CREATE SCHEMA IF NOT EXISTS agent_memory_dev"
```

---

## Best Practices

### 1. Memory Management

**STM Best Practices**:
- Set appropriate `MEMORY_BATCH_SIZE` based on context window
- Use manual summarization for important conversations
- Clean up sessions when conversations end
- Monitor Redis memory usage

**LTM Best Practices**:
- Configure clients before first use
- Use metadata for rich filtering
- Implement proper error handling for LLM failures
- Regularly backup PostgreSQL database
- Monitor table sizes per client

### 2. Performance Optimization

- **Caching**: Client configurations are cached in memory
- **Connection Pooling**: PostgreSQL connections are pooled
- **Indexing**: Ensure proper indexes on frequently queried columns
- **Batch Operations**: Add multiple messages at once
- **Vector Search**: Use HNSW indexes for faster similarity search

### 3. Security

- **API Keys**: Store securely in environment variables or secrets manager
- **Database Credentials**: Use strong passwords, rotate regularly
- **Network Security**: Use TLS for Redis and PostgreSQL connections
- **Input Validation**: All inputs are validated by FastAPI/Pydantic
- **Multi-tenancy**: Table-level isolation prevents cross-client access

### 4. Scalability

- **Horizontal Scaling**: API service is stateless, can scale horizontally
- **Redis Clustering**: Use Redis cluster for high availability
- **PostgreSQL**: Consider read replicas for heavy read workloads
- **Per-Client Tables**: Provides natural sharding strategy
- **Monitoring**: Track table sizes and implement archival strategy

---

## Glossary

| Term | Definition |
|------|------------|
| **STM** | Short-Term Memory - Fast, temporary storage using Redis |
| **LTM** | Long-Term Memory - Persistent storage using PostgreSQL |
| **Langmem** | Memory extraction library for intelligent memory processing |
| **pgvector** | PostgreSQL extension for vector similarity search |
| **Embedding** | Vector representation of text for semantic search |
| **Session** | Isolated conversation context with TTL |
| **Client ID** | Top-level tenant identifier for multi-tenancy |
| **Agent ID** | Specific agent within a client context |
| **User ID** | Individual user identifier |
| **Run ID** | Optional identifier for conversation runs |
| **Boundary Crossing** | When message count crosses batch size threshold |
| **Summarization** | Condensing conversation history into summaries |
| **Semantic Search** | Vector similarity-based search |
| **HNSW** | Hierarchical Navigable Small World graph for fast vector search |

---

## FAQ

**Q: When should I use STM vs LTM?**
A: Use STM for active conversation context that doesn't need to persist long-term. Use LTM for facts, preferences, and information that should be searchable across sessions.

**Q: How does automatic summarization work?**
A: When the message count crosses a MEMORY_BATCH_SIZE boundary (e.g., from 9 to 11 with batch size 10), the system automatically summarizes the conversation and replaces old messages with the summary.

**Q: Can I adjust the batch size?**
A: Yes, set `MEMORY_BATCH_SIZE` environment variable. Default is 10 messages.

**Q: What happens if Langmem fails to extract memories?**
A: The system falls back to storing raw message content with `metadata.extraction_method = "fallback"`.

**Q: How do I search for memories across multiple users?**
A: Omit the `user_id` parameter in search requests to search across all users for a client.

**Q: What's the difference between client_id and application_id?**
A: `client_id` is used for LTM (persistent storage), while `application_id` is used for STM (session management). They can be the same value.

**Q: How do I backup memories?**
A: For STM: Redis RDB/AOF backups. For LTM: PostgreSQL pg_dump per schema or table.

**Q: Can I use custom embedding models?**
A: Yes, configure `EMBEDDING_MODEL` and `EMBEDDER_BASE_URL` to use different embedding providers.

**Q: How much storage does each client need?**
A: Depends on usage. Each memory record is ~2-6KB (text + embedding + metadata). Monitor with `SELECT pg_size_pretty(pg_table_size('schema.client_memories'))`.

**Q: Is the system production-ready?**
A: The core functionality is production-ready. Add authentication, rate limiting, and monitoring for production deployments.

---

## Support & Resources

- **Documentation**: `/docs` (Swagger UI) and `/redoc` (ReDoc)
- **Source Code**: Internal repository
- **Architecture Diagrams**: `docs/architecture.md`
- **Issues**: Contact development team
- **Slack**: #aidaas-agent-memory

---

**Document Version**: 1.0
**Last Updated**: 2025-10-30
**Maintained By**: AIDaaS Development Team
