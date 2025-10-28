# Horizon Smart Service Detection

## Overview

Horizon role now intelligently detects which OpenStack services are deployed in your inventory and **automatically configures** only the necessary dashboards and features.

## Key Features

✅ **Automatic Service Detection**
- Detects services from inventory host groups
- Works with both simple and HA deployment modes

✅ **Dynamic Configuration**
- Only enables dashboards for deployed services
- Only installs UI plugins when needed
- Only creates policy files for active services

✅ **Smart Display**
- Shows only relevant service panels
- Avoids confusion from non-existent services
- Provides clear deployment summary

## Detection Logic

```yaml
service_deployed:
  keystone: detected from 'keystone' or 'controller' groups
  glance: detected from 'glance' or 'controller' groups
  nova: detected from 'nova_*' or 'controller'/'compute' groups
  neutron: detected from 'neutron_*' or 'controller'/'compute' groups
  cinder: detected from 'cinder_*' or 'storage'/'controller' groups
  heat: detected from 'heat' or 'controller' groups
  swift: detected from 'swift' group
  manila: detected from 'manila' group
```

## Example Scenarios

### Minimal Deployment (Core Only)

**Inventory**:
```ini
[controller]
controller01

[compute]
compute01
```

**Result**:
- ✅ Compute (Nova) panel
- ✅ Network (Neutron) panel
- ✅ Identity (Keystone) panel
- ❌ Volume panel (no Cinder)
- ❌ Orchestration panel (no Heat)

### Full Deployment

**Inventory**:
```ini
[controller]
controller01  # Includes all services

[compute]
compute01

[storage]
storage01
```

**Result**:
- ✅ All service panels enabled
- ✅ Heat UI installed
- ✅ All policy files created

### HA Deployment (Selective)

**Inventory**:
```ini
[keystone]
controller01, controller02, controller03

[glance]
controller01

[nova_controller]
controller01, controller02, controller03

[neutron_controller]
controller03

[cinder_controller]
controller01, controller02, controller03

# Note: No heat group
```

**Result**:
- ✅ Compute, Volume, Network, Image panels
- ❌ Orchestration panel (Heat not deployed)
- ❌ Heat UI package not installed

## Deployment Output

### Service Detection

```
TASK [horizon : Display detected services]
==========================================
Detected OpenStack Services:
==========================================
Keystone: True
Glance: True
Nova: True
Neutron: True
Cinder: True
Heat: False
Swift: False
Manila: False
==========================================
```

### Completion Summary

```
TASK [horizon : Display Horizon access info]
==========================================
Horizon Dashboard installed!
==========================================
URL: http://192.168.10.100/dashboard
User: admin
Password: ********
Domain: Default

Enabled service panels:
  - Compute (Nova)
  - Image (Glance)
  - Network (Neutron)
  - Volume (Cinder)

Note: Only deployed services are displayed
==========================================
```

## Benefits

| Before | After |
|--------|-------|
| ❌ Shows all panels (confusing) | ✅ Shows only deployed services |
| ❌ Installs unnecessary packages | ✅ Installs only needed packages |
| ❌ Manual configuration required | ✅ Fully automatic |
| ❌ Error-prone | ✅ Self-adapting |

## Backward Compatibility

✅ **Fully backward compatible**
- Simple mode works as before
- Undefined services default to enabled
- No breaking changes

## Usage

Simply deploy Horizon as usual:

```bash
# Simple mode
ansible-playbook playbooks/deployment/site.yml --tags horizon

# HA mode
ansible-playbook -i inventory/hosts.ha playbooks/deployment/site-ha.yml --tags horizon
```

The detection happens automatically!

## Documentation

For complete details, see:
- **详细说明**: `docs/Horizon智能服务检测说明.md`

---

**Version**: 2.2  
**Date**: 2025-10-28  
**Status**: ✅ Production Ready
