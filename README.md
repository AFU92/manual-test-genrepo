Genrepo manual smoke tests (install + generate repos in each mode)

Overview
- Monorepo con apps a–i para pruebas manuales de `genrepo` (modos y ORMs).
- Cada app contiene su `genrepo.yaml` y, salvo el caso I, un paquete `app/models` mínimo.
- Usa `scripts/smoke.sh` para generar dentro de cada app y verificar firmas/clases.

Prerequisites
- Python 3.10+ on PATH
- `rg` (ripgrep) for fast verification (the script falls back to grep if missing)

Install options (pick one)
- From PyPI (recommended)
  - `python -m venv .venv && source .venv/bin/activate`
  - `pip install --upgrade pip`
  - `pip install genrepo`
- From local artifacts (dist/)
  - `python -m venv .venv && source .venv/bin/activate`
  - `pip install dist/genrepo-*.whl` (or the matching `*.tar.gz`)
- With pipx
  - `pipx install genrepo`

Sanity check
- Installed: `genrepo healthcheck --verbose`
- With uvx (no install): `uvx genrepo healthcheck --verbose`

Run all apps
- `bash scripts/smoke.sh`  # recorre apps a–k y verifica resultados
  - Si no hay `genrepo` en PATH, el script usa `uvx genrepo` automáticamente.
  - Recomendado: instala dependencias por app antes de correr (ver abajo).

Run a single scenario
- You can also follow the inline steps in `scripts/smoke.sh` or run portions manually using the YAMLs in `scenarios/<CASE>/genrepo.yaml`.

Scenarios vs Apps
- Escenarios (`scenarios/`): YAMLs listos para ejecutar de forma aislada con `genrepo generate --config scenarios/<CASE>/genrepo.yaml`. Usan `allow_missing_models: true` para poder probar la forma/cobertura de generación sin requerir que existan los imports reales de modelos. Sirven como plantillas canónicas y para copiar/pegar en otros repos.
- Apps (`apps/`): mini‑proyectos ejecutables end‑to‑end (tienen `app/models` y su propio `genrepo.yaml`). Aquí normalmente `allow_missing_models` es `false` para validar imports reales. Son los casos que corre `scripts/smoke.sh` y donde se verifica el output final.
- Por qué existen ambos: los escenarios documentan la intención y variantes de configuración de manera portable; las apps validan el flujo completo dentro de un proyecto “real”. Así puedes probar rápido la configuración o correr pruebas integrales, según necesites.

Cleanup
- `bash scripts/smoke.sh --cleanup`  # elimina `app/repositories` dentro de cada app

Per-app requirements (aislamiento simple)
- Cada app incluye un `requirements.txt` mínimo con su ORM (p. ej., `sqlmodel` o `SQLAlchemy`).
- Instalar todos en tu venv actual: `bash scripts/install-app-reqs.sh`
- O por app: `pip install -r apps/<case>/requirements.txt`
- Si quieres aislamiento fuerte por app (un venv por carpeta), dime y agrego un script que cree `.venv` en cada app, instale `genrepo` + requirements y ejecute el smoke por app dentro de su venv.

Notes
- Casos con ORM: SQLModel y SQLAlchemy (sync/async). Casos sin ORM: modo stub-only (F, I).
- La app G usa descubrimiento (`models: all`) con `app/models` y stubs mínimos.
- La app I no tiene paquete `app/models` a propósito; usa `stub_only + allow_missing_models: true` para validar generación sin imports reales.
- La verificación usa `rg` cuando es posible; en su ausencia, cae a `grep`.

Structure
- `apps/a-standalone-sqlmodel/`: Standalone + SQLModel (sync) con `User`.
- `apps/b-standalone-sqla-async/`: Standalone + SQLAlchemy (async) con `Invoice`.
- `apps/c-combined-sqlmodel/`: Combined + SQLModel (sync) con `User` + base.
- `apps/d-combined-sqlmodel-async-multi/`: Combined + SQLModel (async) con `User/Order/Product`.
- `apps/e-combined-sqla-multi/`: Combined + SQLAlchemy (sync) con `Customer/Invoice/Item`.
- `apps/f-stub-only/`: Stub-only (sin ORM) con `Report`.
- `apps/g-discover/`: Descubrimiento (`models: all`) con `User/Order`.
- `apps/h-base-only/`: Solo base (SQLModel, sync).
- `apps/i-stub-only-missing-imports/`: Stub-only sin `app/models` (imports faltantes, permitido).
- `apps/j-existing-combined-update/`: Repos preexistentes; re-generar base y agregar métodos personalizados.
 - `apps/k-standalone-mixed-existing-new/`: Standalone; repos viejos con `create` y uno nuevo; agrega `delete` a User, `calculate_tax` a Order, y crea `Invoice` con `create`+`update`.

Using uv to install/run
- Sin instalar (aislado): `uvx genrepo generate` (o cualquier subcomando)
- Instalar en venv con uv:
  - `uv venv && source .venv/bin/activate`
  - `uv pip install --upgrade pip`
  - `uv pip install genrepo`  (o `uv pip install dist/genrepo-*.whl`)
  - Luego: `genrepo healthcheck --verbose` y `bash scripts/smoke.sh`
