# MariaDB Role - Database Creation Refactoring

## Overview

Database and user creation for OpenStack services has been **decoupled** from the MariaDB role and moved to individual service roles.

## Before Refactoring

```
roles/mariadb/tasks/
  └── databases.yml  # Created ALL service databases centrally
```

❌ **Problems:**
- High coupling between MariaDB and application services
- Hard to add new services
- Violates single responsibility principle

## After Refactoring

```
roles/keystone/tasks/database.yml   # Keystone DB
roles/glance/tasks/database.yml     # Glance DB
roles/nova/tasks/database.yml       # Nova DBs (nova_api, nova, nova_cell0, placement)
roles/neutron/tasks/database.yml    # Neutron DB
roles/cinder/tasks/database.yml     # Cinder DB
roles/heat/tasks/database.yml       # Heat DB
```

✅ **Benefits:**
- **Decoupled**: MariaDB role only manages MariaDB itself
- **Modular**: Each service manages its own database
- **Flexible**: Easy to add/modify services independently
- **Clear responsibility**: Database config stays with service config

## File Changes

### New Files
- `roles/keystone/tasks/database.yml`
- `roles/glance/tasks/database.yml`
- `roles/nova/tasks/database.yml`
- `roles/neutron/tasks/database.yml`
- `roles/cinder/tasks/database.yml`
- `roles/heat/tasks/database.yml`

### Modified Files
- `roles/keystone/tasks/main.yml` - Added database creation step
- `roles/glance/tasks/main.yml` - Added database creation step
- `roles/nova/tasks/main.yml` - Added database creation step
- `roles/neutron/tasks/main.yml` - Added database creation step
- `roles/cinder/tasks/main.yml` - Added database creation step
- `roles/heat/tasks/main.yml` - Added database creation step
- `roles/mariadb/tasks/main.yml` - Removed databases.yml call
- `roles/mariadb/tasks/databases.yml` - Replaced with deprecation notice

### Backup Files
- `roles/mariadb/tasks/databases.yml.bak` - Original content backup

## Implementation Details

### Auto-detect MariaDB Host Group

Each service automatically detects the MariaDB host group:

```yaml
- name: Determine MariaDB host group
  set_fact:
    mariadb_group: "{{ 'mariadb' if 'mariadb' in groups else 'controller' }}"
  run_once: true
```

Supports both:
- **Simple mode**: MariaDB on `controller` group
- **HA mode**: MariaDB on dedicated `mariadb` group

### Database Creation via Delegation

Database operations are delegated to the MariaDB node:

```yaml
- name: Create database
  mysql_db:
    name: service_name
    state: present
  delegate_to: "{{ groups[mariadb_group][0] }}"
  run_once: true
```

### Execution Control

Database creation runs only on the first controller node:

```yaml
when: inventory_hostname == groups['controller'][0]
```

## Compatibility

✅ **Fully backward compatible** with both deployment modes:
- Simple mode (single/few nodes)
- HA mode (distributed cluster)

✅ **No changes required** to:
- Playbooks
- Inventory files
- Variable configuration

## Testing

### Simple Mode
```bash
ansible-playbook playbooks/deployment/site.yml
ansible-playbook playbooks/deployment/site.yml --tags keystone
```

### HA Mode
```bash
ansible-playbook -i inventory/hosts.ha playbooks/deployment/site-ha.yml
ansible-playbook -i inventory/hosts.ha playbooks/deployment/deploy-control.yml
```

### Verify Databases
```bash
mysql -uroot -p -e "SHOW DATABASES;"
mysql -uroot -p -e "SELECT user, host FROM mysql.user WHERE user IN ('keystone','glance','nova','neutron','cinder','heat');"
```

## Rollback

If needed, restore original behavior:

1. Restore `databases.yml.bak` → `databases.yml`
2. Re-add database creation call in `roles/mariadb/tasks/main.yml`
3. Remove database creation from service roles
4. Delete service `database.yml` files

## Documentation

For complete details, see:
- **docs/数据库创建重构说明.md** - Full refactoring documentation (Chinese)

---

**Refactor Date**: 2025-10-28  
**Status**: ✅ Complete  
**Compatibility**: Fully backward compatible
