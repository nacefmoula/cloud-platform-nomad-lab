version: 2

ethernets:

  ens3:
    dhcp4: false
    addresses:
      - ${management_ip}/24

    routes:
      - to: default
        via: 192.168.10.1

    nameservers:
      addresses:
%{ for dns in dns_servers ~}
        - ${dns}
%{ endfor ~}

  ens4:
    dhcp4: false
    addresses:
      - ${cluster_ip}/24

  ens5:
    dhcp4: false
    addresses:
      - ${application_ip}/24
