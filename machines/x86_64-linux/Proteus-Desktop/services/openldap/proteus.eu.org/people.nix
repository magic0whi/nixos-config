{
  config,
  baseDN,
  const,
  ...
}:
''
  dn: ou=People,${baseDN}
  objectClass: top
  objectClass: organizationalUnit
  ou: People

  dn: uid=${const.username},ou=People,${baseDN}
  objectClass: top
  objectClass: person
  objectClass: organizationalPerson
  objectClass: inetOrgPerson
  objectClass: posixAccount
  objectClass: shadowAccount
  uid: ${const.username}
  cn: ${const.user.fullName}
  sn: ${const.user.family}
  givenName: ${const.user.given}
  title: ${const.user.title}
  mail: ${const.email}
  labeledURI: https://misc.s3-pub.${const.domain}/siameseemoji_agadmqeaaspumeu.png
  loginShell: /bin/zsh
  uidNumber: ${toString config.users.users.${const.username}.uid}
  gidNumber: ${toString config.users.groups.users.gid}
  homeDirectory: ${config.users.users.${const.username}.home}
  description: Primary personal account
  userPassword: ${const.hashes.ldap.people.mainUser}

  dn: uid=father,ou=People,${baseDN}
  objectClass: top
  objectClass: person
  objectClass: organizationalPerson
  objectClass: inetOrgPerson
  uid: father
  cn: Father Family
  sn: Family
  givenName: Father
  mail: father@${const.domain}
  description: Account for self-hosted services
  userPassword: ${const.hashes.ldap.people.father}

  dn: uid=mother,ou=People,${baseDN}
  objectClass: top
  objectClass: person
  objectClass: organizationalPerson
  objectClass: inetOrgPerson
  uid: mother
  cn: Mother Family
  sn: Family
  givenName: Mother
  mail: mother@${const.domain}
  description: Account for self-hosted services
  userPassword: ${const.hashes.ldap.people.mother}
''
