# Octavia Files Directory

This directory should contain the Amphora image file.

## Required File

Place the Amphora image in this directory:

```
test-only-amphora-x64-haproxy-ubuntu-bionic.qcow2
```

## Download Amphora Image

For OpenStack Stein, download the image:

```bash
wget https://tarballs.openstack.org/octavia/test-images/test-only-amphora-x64-haproxy-ubuntu-bionic.qcow2
```

## File Size

The Amphora image is approximately **350-450 MB**.

## Verification

After downloading, verify the file:

```bash
ls -lh test-only-amphora-x64-haproxy-ubuntu-bionic.qcow2
file test-only-amphora-x64-haproxy-ubuntu-bionic.qcow2

# Expected output:
# test-only-amphora-x64-haproxy-ubuntu-bionic.qcow2: QEMU QCOW2 Image (v3), ...
```

## Configuration

The deployment is configured to use this local image by default:

```yaml
# inventory/group_vars/all.yml
octavia_amp_image_local: true
octavia_amp_image_filename: "test-only-amphora-x64-haproxy-ubuntu-bionic.qcow2"
```

## Benefits of Using Local Image

✅ **Faster deployment** - No network download time  
✅ **Reliable** - No dependency on external network  
✅ **Repeatable** - Same image for all deployments  
✅ **Offline capable** - Can deploy without internet access

## Alternative: Download During Deployment

If you prefer to download during deployment, set:

```yaml
octavia_amp_image_local: false
octavia_amp_image_url: "https://tarballs.openstack.org/octavia/test-images/test-only-amphora-x64-haproxy-ubuntu-bionic.qcow2"
```

**Note**: This is not recommended as it requires internet access and takes longer.
