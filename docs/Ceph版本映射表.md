# OpenStack 与 Ceph 版本对照表

本文档说明不同 OpenStack 版本对应的推荐 Ceph 版本。

## 版本对照

| OpenStack 版本 | 发布时间 | Ceph 版本 | Ceph 发布时间 | 说明 |
|---------------|---------|----------|--------------|------|
| Queens        | 2018.02 | Luminous | 2017.08      | 稳定组合 |
| Rocky         | 2018.08 | Luminous | 2017.08      | 稳定组合 |
| Stein         | 2019.04 | Nautilus | 2019.03      | 推荐组合 |
| Train         | 2019.10 | Nautilus | 2019.03      | 推荐组合 |
| Ussuri        | 2020.05 | Octopus  | 2020.03      | 推荐组合 |
| Victoria      | 2020.10 | Octopus  | 2020.03      | 推荐组合 |
| Wallaby       | 2021.04 | Pacific  | 2021.03      | 推荐组合 |

## Ceph 版本特性

### Luminous (12.x)
- 首个 LTS 版本
- BlueStore 存储引擎稳定
- 支持 RGW 多站点同步
- 适用于 Queens/Rocky

### Nautilus (14.x)
- 第二个 LTS 版本
- 改进的 Dashboard
- 更好的性能和稳定性
- 适用于 Stein/Train

### Octopus (15.x)
- 第三个 LTS 版本
- 增强的监控和管理
- 改进的 RBD 镜像
- 适用于 Ussuri/Victoria

### Pacific (16.x)
- 第四个 LTS 版本
- 全新的 Cephadm 部署工具
- 改进的性能
- 适用于 Wallaby

## YUM 源配置

项目会根据选择的 OpenStack 版本自动配置对应的 Ceph 源：

```ini
[centos-ceph-{version}]
name=CentOS-$releasever - Ceph {Version}
baseurl=https://repo.huaweicloud.com/centos/7/storage/x86_64/ceph-{version}/
gpgcheck=0
enabled=1
```

## 其他依赖源

### QEMU EV
提供更新的 QEMU/KVM 虚拟化支持，所有版本通用：

```ini
[centos-qemu-ev]
name=CentOS-$releasever - QEMU EV
baseurl=https://mirrors.aliyun.com/centos/$releasever/virt/$basearch/kvm-common/
```

### NFS Ganesha
用于 NFS 共享存储后端：

```ini
[centos-nfs-ganesha28]
name=CentOS-$releasever - NFS Ganesha 2.8
baseurl=https://repo.huaweicloud.com/centos/7/storage/x86_64/nfs-ganesha-28/
```

## 配置说明

在 `group_vars/all.yml` 中配置：

```yaml
# 选择 OpenStack 版本
openstack_release: train

# Ceph 版本会自动根据 OpenStack 版本选择
ceph_release: "{{ ceph_release_mapping[openstack_release] }}"
```

## 注意事项

1. **版本兼容性**: 建议使用表中推荐的组合，确保最佳兼容性
2. **升级路径**: 升级时需要同时考虑 OpenStack 和 Ceph 的升级路径
3. **LTS 版本**: Luminous、Nautilus、Octopus、Pacific 都是 LTS 版本，支持周期更长
4. **测试环境**: 生产环境部署前建议在测试环境验证版本组合

## 参考资料

- [OpenStack Releases](https://releases.openstack.org/)
- [Ceph Releases](https://docs.ceph.com/en/latest/releases/)
- [OpenStack Ceph Integration](https://docs.openstack.org/cinder/latest/configuration/block-storage/drivers/ceph-rbd-volume-driver.html)
