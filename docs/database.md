# Modelagem do banco de dados

Banco: **PostgreSQL**. Migrations: **Flyway**. Busca textual: extensão **`pg_trgm`**.

## Diagrama

```mermaid
erDiagram
    users ||--o{ reviews : escreve
    users ||--o{ lists : cria
    users ||--o{ favorite_sneakers : favorita
    users ||--o{ favorite_brands : favorita
    users ||--o{ refresh_tokens : possui
    brands ||--o{ sneakers : fabrica
    brands ||--o{ favorite_brands : ""
    sneakers ||--o{ reviews : recebe
    sneakers ||--o{ favorite_sneakers : ""
    sneakers ||--o{ list_items : ""
    sneakers ||--o{ external_refs : "importado de"
    lists ||--o{ list_items : contem

    users {
        uuid id PK
        varchar username UK
        varchar email UK
        varchar password_hash
        varchar display_name
        text bio
        varchar avatar_url
        varchar role "USER | MODERATOR | ADMIN"
        timestamptz created_at
        timestamptz updated_at
    }
    refresh_tokens {
        uuid id PK
        uuid user_id FK
        varchar token_hash
        timestamptz expires_at
        timestamptz revoked_at
    }
    brands {
        uuid id PK
        varchar name
        varchar slug UK
        varchar logo_url
    }
    sneakers {
        uuid id PK
        uuid brand_id FK
        varchar name
        varchar model
        varchar colorway
        varchar sku UK "opcional"
        varchar slug UK
        date release_date
        varchar gender
        int retail_price_cents
        char retail_currency
        text description
        varchar image_url
        varchar status "PUBLISHED | PENDING"
        uuid created_by FK "opcional"
        timestamptz created_at
        timestamptz updated_at
    }
    external_refs {
        uuid sneaker_id FK
        varchar provider "STOCKX..."
        varchar external_id
        varchar external_slug
        boolean enriched
        timestamptz last_synced_at
    }
    reviews {
        uuid id PK
        uuid user_id FK
        uuid sneaker_id FK
        smallint rating "1-10 = 0.5 a 5 estrelas"
        text body "opcional"
        timestamptz created_at
        timestamptz updated_at
    }
    favorite_sneakers {
        uuid user_id PK
        uuid sneaker_id PK
        timestamptz created_at
    }
    favorite_brands {
        uuid user_id PK
        uuid brand_id PK
        timestamptz created_at
    }
    lists {
        uuid id PK
        uuid user_id FK
        varchar title
        text description
        boolean is_public
        boolean is_ranked
        timestamptz created_at
        timestamptz updated_at
    }
    list_items {
        uuid list_id PK
        uuid sneaker_id PK
        int position
        text note
    }
```

## Regras e restrições

| Tabela | Regra |
|---|---|
| `reviews` | **Uma review por usuário por sneaker**: `UNIQUE (user_id, sneaker_id)`. O usuário edita a review existente. |
| `reviews.rating` | Estrelas de **0,5 a 5**, armazenadas como inteiro de **1 a 10** (`CHECK (rating BETWEEN 1 AND 10)`). A conversão `rating / 2.0` é feita na apresentação. |
| `favorite_sneakers`, `favorite_brands` | Favoritos **ilimitados**. PK composta impede duplicidade. |
| `external_refs` | `UNIQUE (provider, external_id)`. Sneakers da comunidade não têm ref externa. |
| `sneakers.sku` | Único quando presente (modelos da comunidade podem não ter SKU). |
| `sneakers.status` | No MVP tudo entra como `PUBLISHED`; `PENDING` prepara a moderação futura. |

## Decisões de design

1. **`external_refs` separada de `sneakers`**: o domínio não conhece a StockX. Adicionar outra fonte (ex.: GOAT) é só mais uma linha. O campo `enriched` controla quando já buscamos o detalhe completo, economizando créditos da API.
2. **Preço em centavos (inteiro)**: evita erros de ponto flutuante com dinheiro.
3. **Nota como inteiro de 1 a 10**: meia estrela sem problemas de arredondamento.
4. **UUID como identificador**: não expõe volume de registros e facilita importações.
5. **Domínio ≠ tabela**: a entidade de domínio (`Sneaker`) é Kotlin puro. A entidade JPA fica na camada de infraestrutura, com um mapper entre as duas.

## Mapeamento da fonte externa (pckt.sh / StockX)

| Campo StockX | Destino |
|---|---|
| `title` | `sneakers.name` |
| `brand` | `brands.name` |
| `model` | `sneakers.model` |
| `sku` | `sneakers.sku` |
| `slug` | `external_refs.external_slug` (e base para `sneakers.slug`) |
| `id` | `external_refs.external_id` |
| `gender` | `sneakers.gender` |
| `image_url` | `sneakers.image_url` |
| `description` | `sneakers.description` (pode vir vazio) |
| `traits[Colorway]` | `sneakers.colorway` |
| `traits[Release Date]` | `sneakers.release_date` |
| `traits[Retail Price]` | `sneakers.retail_price_cents` (× 100, moeda USD) |

## Fora do MVP (futuro)

- Vitrine "Top 4" no perfil
- Diário de uso (várias entradas por sneaker)
- Seguir usuários / feed
- "Minha coleção" (pares que o usuário possui, com tamanho)
- Galeria e imagens 360° (`sneaker_images`)
