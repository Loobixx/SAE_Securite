#recuperation de la carte reseau ethernet physique
$nic = Get-NetAdapter -Physical | Select-Object -First 1

#nettoyage d'une eventuelle ancienne ip et configuration de l'ip fixe
Remove-NetIPAddress -InterfaceIndex $nic.ifIndex -Confirm:$false -ErrorAction SilentlyContinue
Remove-NetRoute -InterfaceIndex $nic.ifIndex -Confirm:$false -ErrorAction SilentlyContinue
New-NetIPAddress -InterfaceIndex $nic.ifIndex -IPAddress "172.16.20.10" -PrefixLength 24 -DefaultGateway "172.16.20.254"
Set-DnsClientServerAddress -InterfaceIndex $nic.ifIndex -ServerAddresses "127.0.0.1"

#renommage du serveur et redemarrage obligatoire avant AD
Rename-Computer -NewName "DC01-AD" -Force -Restart

#installation des roles AD DS, DNS et DHCP
Install-WindowsFeature -Name AD-Domain-Services, DNS, DHCP -IncludeManagementTools

#promotion en controleur de domaine valdore.local (redemarre automatiquement)
$mdpDsrm = ConvertTo-SecureString "ValdoreDsrm2026!" -AsPlainText -Force
Install-ADDSForest -DomainName "valdore.local" -DomainNetbiosName "VALDORE" -SafeModeAdministratorPassword $mdpDsrm -InstallDns:$true -Force:$true

#creation de l'OU racine et des sous-OU par service
$racine = "DC=valdore,DC=local"
New-ADOrganizationalUnit -Name "Valdore_Services" -Path $racine
$base = "OU=Valdore_Services,$racine"

$services = @("Direction", "Commercial", "Consultants", "Admin_RH_Finance", "Communication", "Informatique", "Groupes", "Postes", "Serveurs")
foreach ($s in $services) {
    New-ADOrganizationalUnit -Name $s -Path $base
}

#creation des groupes de securite pour les regles d'acces
$ouGroupes = "OU=Groupes,$base"
$groupes = @(
    "GG_Tous_Salaries",
    "GG_Direction",
    "GG_Commercial",
    "GG_Consultants",
    "GG_Admin_RH_Finance",
    "GG_Communication",
    "GG_Informatique",
    "GG_Teletravailleurs",
    "GG_Projet_SommeLittoral"
)
foreach ($g in $groupes) {
    New-ADGroup -Name $g -GroupScope Global -GroupCategory Security -Path $ouGroupes
}

#creation du compte admin nominatif (exigence Q3)
$mdpAdmin = ConvertTo-SecureString "ValdoreAdm2026!" -AsPlainText -Force
New-ADUser -Name "adm-charles" -SamAccountName "adm-charles" -UserPrincipalName "adm-charles@valdore.local" -Path "OU=Informatique,$base" -AccountPassword $mdpAdmin -Enabled $true
Add-ADGroupMember -Identity "GG_Informatique" -Members "adm-charles"
$adminDomaine = Get-ADGroup -Filter {AdminCount -eq 1 -and (Name -eq "Admins du domaine" -or Name -eq "Domain Admins")}
if ($adminDomaine) { Add-ADGroupMember -Identity $adminDomaine -Members "adm-charles" }

#creation de 22 salaries fictifs repartis dans les 5 services
$mdpUser = ConvertTo-SecureString "Valdore2026!" -AsPlainText -Force
$salaries = @(
    @{Prenom="Helene"; Nom="Marchand"; Service="Direction"; Groupe="GG_Direction"; Teletravail=$false; Somme=$false},
    @{Prenom="Laurent"; Nom="Mercier"; Service="Direction"; Groupe="GG_Direction"; Teletravail=$false; Somme=$false},
    @{Prenom="Thomas"; Nom="Girard"; Service="Admin_RH_Finance"; Groupe="GG_Admin_RH_Finance"; Teletravail=$false; Somme=$false},
    @{Prenom="Claire"; Nom="Moreau"; Service="Admin_RH_Finance"; Groupe="GG_Admin_RH_Finance"; Teletravail=$true; Somme=$false},
    @{Prenom="Sophie"; Nom="Lefevre"; Service="Admin_RH_Finance"; Groupe="GG_Admin_RH_Finance"; Teletravail=$false; Somme=$false},
    @{Prenom="Nicolas"; Nom="Dubois"; Service="Commercial"; Groupe="GG_Commercial"; Teletravail=$true; Somme=$true},
    @{Prenom="Camille"; Nom="Laurent"; Service="Commercial"; Groupe="GG_Commercial"; Teletravail=$true; Somme=$true},
    @{Prenom="Julien"; Nom="Simon"; Service="Commercial"; Groupe="GG_Commercial"; Teletravail=$true; Somme=$false},
    @{Prenom="Manon"; Nom="Michel"; Service="Commercial"; Groupe="GG_Commercial"; Teletravail=$false; Somme=$false},
    @{Prenom="Antoine"; Nom="Leroy"; Service="Consultants"; Groupe="GG_Consultants"; Teletravail=$true; Somme=$true},
    @{Prenom="Emma"; Nom="Roux"; Service="Consultants"; Groupe="GG_Consultants"; Teletravail=$true; Somme=$true},
    @{Prenom="Lucas"; Nom="David"; Service="Consultants"; Groupe="GG_Consultants"; Teletravail=$true; Somme=$true},
    @{Prenom="Chloe"; Nom="Bertrand"; Service="Consultants"; Groupe="GG_Consultants"; Teletravail=$true; Somme=$false},
    @{Prenom="Maxime"; Nom="Morel"; Service="Consultants"; Groupe="GG_Consultants"; Teletravail=$true; Somme=$false},
    @{Prenom="Sarah"; Nom="Fournier"; Service="Consultants"; Groupe="GG_Consultants"; Teletravail=$true; Somme=$true},
    @{Prenom="Hugo"; Nom="Girault"; Service="Consultants"; Groupe="GG_Consultants"; Teletravail=$true; Somme=$false},
    @{Prenom="Ines"; Nom="Bonnet"; Service="Consultants"; Groupe="GG_Consultants"; Teletravail=$false; Somme=$false},
    @{Prenom="Paul"; Nom="Francois"; Service="Consultants"; Groupe="GG_Consultants"; Teletravail=$true; Somme=$true},
    @{Prenom="Julie"; Nom="Martinez"; Service="Communication"; Groupe="GG_Communication"; Teletravail=$false; Somme=$false},
    @{Prenom="Romain"; Nom="Legrand"; Service="Communication"; Groupe="GG_Communication"; Teletravail=$true; Somme=$false},
    @{Prenom="Lea"; Nom="Garnier"; Service="Communication"; Groupe="GG_Communication"; Teletravail=$false; Somme=$false},
    @{Prenom="Arthur"; Nom="Faure"; Service="Communication"; Groupe="GG_Communication"; Teletravail=$false; Somme=$false}
)

foreach ($u in $salaries) {
    $login = ($u.Prenom + "." + $u.Nom).ToLower()
    $nomComplet = $u.Prenom + " " + $u.Nom
    New-ADUser -Name $nomComplet -GivenName $u.Prenom -Surname $u.Nom -SamAccountName $login -UserPrincipalName "$login@valdore.local" -EmailAddress "$login@valdore-services.fr" -Path "OU=$($u.Service),$base" -AccountPassword $mdpUser -Enabled $true
    Add-ADGroupMember -Identity "GG_Tous_Salaries" -Members $login
    Add-ADGroupMember -Identity $u.Groupe -Members $login
    if ($u.Teletravail) { Add-ADGroupMember -Identity "GG_Teletravailleurs" -Members $login }
    if ($u.Somme) { Add-ADGroupMember -Identity "GG_Projet_SommeLittoral" -Members $login }
}

#configuration du serveur DHCP pour le VLAN 10 (Postes)
Add-DhcpServerInDC -DnsName "dc01-ad.valdore.local" -IPAddress "172.16.20.10"
Set-ItemProperty -Path "registry::HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\ServerManager\Roles\12" -Name "ConfigurationState" -Value 2 -ErrorAction SilentlyContinue
Add-DhcpServerv4Scope -Name "VLAN10_Postes" -StartRange 172.16.10.10 -EndRange 172.16.10.200 -SubnetMask 255.255.255.0 -State Active
Set-DhcpServerv4OptionValue -ScopeId 172.16.10.0 -Router 172.16.10.254 -DnsServer 172.16.20.10 -DnsDomain "valdore.local"

#ajout des enregistrements DNS internes (valdore.local)
Add-DnsServerResourceRecordA -ZoneName "valdore.local" -Name "srv-file-db" -IPv4Address "172.16.20.20"
Add-DnsServerResourceRecordA -ZoneName "valdore.local" -Name "srv-mon-bkp" -IPv4Address "172.16.20.30"
Add-DnsServerResourceRecordA -ZoneName "valdore.local" -Name "srv-dmz-web" -IPv4Address "172.16.30.10"

#creation de la zone DNS publique simulee (valdore-services.fr)
Add-DnsServerPrimaryZone -Name "valdore-services.fr" -ReplicationScope "Forest"
Add-DnsServerResourceRecordA -ZoneName "valdore-services.fr" -Name "www" -IPv4Address "203.0.113.2"
Add-DnsServerResourceRecordA -ZoneName "valdore-services.fr" -Name "extranet" -IPv4Address "203.0.113.2"
Add-DnsServerResourceRecordA -ZoneName "valdore-services.fr" -Name "mail" -IPv4Address "203.0.113.2"

#### GPO
#durcissement de la politique de mots de passe et verrouillage du domaine
Set-ADDefaultDomainPasswordPolicy -Identity "valdore.local" -MinPasswordLength 12 -ComplexityEnabled $true -LockoutThreshold 5 -LockoutDuration "00:15:00" -LockoutObservationWindow "00:15:00"

#creation et liaison d'une GPO de securite sur l'OU Postes
New-GPO -Name "GPO_Securite_Postes" | New-GPLink -Target "OU=Postes,OU=Valdore_Services,DC=valdore,DC=local"

#verrouillage automatique de la session apres 10 minutes d'inactivite
Set-GPRegistryValue -Name "GPO_Securite_Postes" -Key "HKCU\Software\Policies\Microsoft\Windows\Control Panel\Desktop" -ValueName "ScreenSaveActive" -Type String -Value "1"
Set-GPRegistryValue -Name "GPO_Securite_Postes" -Key "HKCU\Software\Policies\Microsoft\Windows\Control Panel\Desktop" -ValueName "ScreenSaverIsSecure" -Type String -Value "1"
Set-GPRegistryValue -Name "GPO_Securite_Postes" -Key "HKCU\Software\Policies\Microsoft\Windows\Control Panel\Desktop" -ValueName "ScreenSaveTimeOut" -Type String -Value "600"

#blocage de l'invite de commandes pour les utilisateurs standards
Set-GPRegistryValue -Name "GPO_Securite_Postes" -Key "HKCU\Software\Policies\Microsoft\Windows\System" -ValueName "DisableCMD" -Type DWord -Value 1
