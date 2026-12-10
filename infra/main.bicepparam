using 'main.bicep'

param prefix = 'vmmonlab'
param location = 'brazilsouth'
param adminUsername = 'azureuser'
// Troque pela sua chave pública: cat ~/.ssh/id_ed25519.pub
param adminPublicKey = 'ssh-ed25519 AAAA... usuario@maquina'
param alertEmail = 'voce@exemplo.com'
param retentionInDays = 30
param sendActivityLog = true
