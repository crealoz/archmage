# REST API of %%{module}

For the software that talks to this shop. Base URL: `https://<shop>/rest/V1`, bodies in JSON.

## Authentication

Every request needs `Authorization: Bearer <token>`.

- **A service (ERP, warehouse)**: create an integration in System > Integrations, limited to the resources below,
  and sign the requests with OAuth 1.0a. Its access token only works alone, as a Bearer token, when Stores >
  Configuration > Services > OAuth > "Allow OAuth Access Tokens to be used as standalone Bearer tokens" is on.
- **A person (mobile app)**: an admin user whose role has the resources below. With Magento's two-factor
  authentication, the token comes from the provider of the user, for example
  `POST /tfa/provider/google/authenticate` with `{"username": "…", "password": "…", "otp": "123456"}`. Without it,
  `POST /integration/admin/token` with `{"username": "…", "password": "…"}`. It lasts 4 hours by default.

## Requests

| Request | Does | Resource |
|---|---|---|
| `GET /%%{apiPath}/search?searchCriteria[pageSize]=20` | list, filter, sort | `%%{module}::%%{entity}` |
| `GET /%%{apiPath}/:id` | read one | `%%{module}::%%{entity}` |
| `POST /%%{apiPath}` | create, without an id | `%%{module}::%%{entity}_save` |
| `PUT /%%{apiPath}/:id` | update: send every required field; an optional one left out keeps its value | `%%{module}::%%{entity}_save` |
| `DELETE /%%{apiPath}/:id` | delete | `%%{module}::%%{entity}_delete` |
%%[order
| `PUT /orders/:orderId/%%{entityPath}` with `{"%%{pkVar}": 1}` | assign to an order | `%%{module}::order_assign` |
| `DELETE /orders/:orderId/%%{entityPath}` | remove from an order | `%%{module}::order_assign` |
%%]order

`:orderId` and `:id` are the internal ids (`entity_id` of the order), not the number the customer sees.
%%[order
Orders read from the API (`GET /orders/:orderId`) carry the value in `extension_attributes.%%{pk}`.
%%]order

## Fields

| Field | Type | |
|---|---|---|
%%{apiFields}

`%%{pk}`, `created_at` and `updated_at` are returned, never sent on creation.

```bash
curl -X POST 'https://<shop>/rest/V1/%%{apiPath}' \
  -H 'Authorization: Bearer <token>' -H 'Content-Type: application/json' \
  -d '%%{apiBody}'
```

## Errors

| Status | Meaning |
|---|---|
| 400 | outside this contract or refused by a rule: unknown field, wrong type, missing or invalid value |
| 401 | no token, expired token, or a resource the role does not have |
| 404 | this record or this order does not exist |

The message has placeholders, their values come beside it, as a list or by name:

```json
{"message": "\"%1\" is required.", "parameters": ["%%{titleField}"]}
```

Nothing is changed when the status is not 200.
