{
  baseDN,
  pkgs,
  machineConfigs,
  const,
  ...
}:
let
  machine_config.authelia = machineConfigs.${const.networking.findFirstHostBySubdomain "auth"}.config;
in
''
  dn: ou=ServiceAccounts,${baseDN}
  objectClass: top
  objectClass: organizationalUnit
  ou: ServiceAccounts

  dn: uid=atuin,ou=ServiceAccounts,${baseDN}
  objectClass: top
  objectClass: person
  objectClass: organizationalPerson
  objectClass: inetOrgPerson
  # objectClass: posixAccount
  uid: atuin
  o: Proteus Homelab
  cn: Atuin Database Auth Service
  sn: Service
  # loginShell: ${pkgs.shadow}/bin/nologin
  # homeDirectory: /var/empty
  description: Dedicated LDAP account for authenticating database user
  userPassword: ${const.hashes.ldap.service.atuin}

  dn: uid=postgres,ou=ServiceAccounts,${baseDN}
  objectClass: top
  objectClass: person
  objectClass: organizationalPerson
  objectClass: inetOrgPerson
  uid: postgres
  o: Proteus Homelab
  cn: PostgreSQL Database Auth Service
  sn: Service
  description: Dedicated LDAP account for authenticating database user
  userPassword: ${const.hashes.ldap.service.postgres}

  dn: uid=immich,ou=ServiceAccounts,${baseDN}
  objectClass: top
  objectClass: person
  objectClass: organizationalPerson
  objectClass: inetOrgPerson
  uid: immich
  o: Proteus Homelab
  cn: Immich Database Auth Service
  sn: Service
  description: Dedicated LDAP account for authenticating database user
  userPassword: ${const.hashes.ldap.service.immich}

  dn: uid=paperless,ou=ServiceAccounts,${baseDN}
  objectClass: top
  objectClass: person
  objectClass: organizationalPerson
  objectClass: inetOrgPerson
  uid: paperless
  o: Proteus Homelab
  sn: Service
  cn: Paperless Database Auth Service
  description: Dedicated LDAP account for authenticating database user
  userPassword: ${const.hashes.ldap.service.paperless}

  dn: uid=${machine_config.authelia.services.authelia.instances.main.user},ou=ServiceAccounts,${baseDN}
  objectClass: top
  objectClass: person
  objectClass: organizationalPerson
  objectClass: inetOrgPerson
  uid: ${machine_config.authelia.services.authelia.instances.main.user}
  o: Proteus Homelab
  sn: Service
  cn: Authelia Service & Authelia Database Auth Service
  description: Dedicated LDAP account for Authelia to query the directory & authenticating database user
  userPassword: ${const.hashes.ldap.service.authelia}

  dn: uid=nextcloud,ou=ServiceAccounts,${baseDN}
  objectClass: top
  objectClass: person
  objectClass: organizationalPerson
  objectClass: inetOrgPerson
  uid: nextcloud
  o: Proteus Homelab
  sn: Service
  cn: Nextcloud Database Auth Service
  description: Dedicated LDAP account for authenticating database user
  userPassword: ${const.hashes.ldap.service.nextcloud}

  dn: uid=sssd,ou=ServiceAccounts,${baseDN}
  objectClass: top
  objectClass: person
  objectClass: organizationalPerson
  objectClass: inetOrgPerson
  uid: sssd
  o: Proteus Homelab
  sn: Service
  cn: SSSD Service
  description: Dedicated LDAP account for SSSD to query the directory
  userPassword: ${const.hashes.ldap.service.sssd}

  dn: uid=forgejo,ou=ServiceAccounts,${baseDN}
  objectClass: top
  objectClass: person
  objectClass: organizationalPerson
  objectClass: inetOrgPerson
  uid: forgejo
  o: Proteus Homelab
  sn: Service
  cn: Forgejo Database Auth Service
  description: Dedicated LDAP account for authenticating database user
  userPassword: ${const.hashes.ldap.service.forgejo}

  dn: uid=niks3,ou=ServiceAccounts,${baseDN}
  objectClass: top
  objectClass: person
  objectClass: organizationalPerson
  objectClass: inetOrgPerson
  uid: niks3
  o: Proteus Homelab
  sn: Service
  cn: Niks3 Database Auth Service
  description: Dedicated LDAP account for authenticating database user
  userPassword: ${const.hashes.ldap.service.niks3}

  dn: uid=grafana,ou=ServiceAccounts,${baseDN}
  objectClass: top
  objectClass: person
  objectClass: organizationalPerson
  objectClass: inetOrgPerson
  uid: grafana
  o: Proteus Homelab
  cn: Metric Service
  sn: Service
  description: Dedicated LDAP account for authenticating database user
  userPassword: ${const.hashes.ldap.service.grafana}

  dn: uid=prometheus,ou=ServiceAccounts,${baseDN}
  objectClass: top
  objectClass: person
  objectClass: organizationalPerson
  objectClass: inetOrgPerson
  uid: prometheus
  o: Proteus Homelab
  cn: Metric Service
  sn: Service
  description: Dedicated LDAP account for Prometheus Basic Auth
  userPassword: ${const.hashes.ldap.service.prometheus}

  dn: uid=homebox,ou=ServiceAccounts,${baseDN}
  objectClass: top
  objectClass: person
  objectClass: organizationalPerson
  objectClass: inetOrgPerson
  uid: homebox
  o: Proteus Homelab
  cn: HomeBox Service
  sn: Service
  description: Dedicated LDAP account for authenticating database user
  userPassword: ${const.hashes.ldap.service.homebox}
''
