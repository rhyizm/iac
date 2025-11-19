@description('リソースを作成するリージョン。記事に合わせて既定値をJapan Eastに設定。')
param location string = 'japaneast'

@description('仮想マシンの名前')
param vmName string = 'oss20b-t4'

@description('管理ユーザー名')
param adminUsername string = 'azureuser'

@description('SSH公開鍵 (デプロイ時に指定)')
@secure()
param sshPublicKey string

@description('VMサイズ')
param vmSize string = 'Standard_NC4as_T4_v3'

@description('Ubuntu 24.04 LTS Gen2 イメージのリファレンス')
var imageReference = {
  publisher: 'Canonical'
  offer: 'ubuntu-24_04-lts'
  sku: 'server'
  version: 'latest'
}

// ネットワーク関連リソース
resource vnet 'Microsoft.Network/virtualNetworks@2023-09-01' = {
  name: '${vmName}-vnet'
  location: location
  properties: {
    addressSpace: {
      addressPrefixes: [
        '10.0.0.0/16'
      ]
    }
    subnets: [
      {
        name: 'default'
        properties: {
          addressPrefix: '10.0.0.0/24'
        }
      }
    ]
  }
}

resource publicIP 'Microsoft.Network/publicIPAddresses@2023-09-01' = {
  name: '${vmName}-ip'
  location: location
  sku: {
    name: 'Standard'
  }
  properties: {
    publicIPAllocationMethod: 'Static'
  }
}

resource nsg 'Microsoft.Network/networkSecurityGroups@2023-09-01' = {
  name: '${vmName}-nsg'
  location: location
  properties: {
    securityRules: [
      {
        name: 'SSH'
        properties: {
          priority: 1000
          protocol: 'Tcp'
          access: 'Allow'
          direction: 'Inbound'
          sourceAddressPrefix: '*' // 必要に応じて自分のIPのみに制限してください
          sourcePortRange: '*'
          destinationAddressPrefix: '*'
          destinationPortRange: '22'
        }
      }
    ]
  }
}

resource nic 'Microsoft.Network/networkInterfaces@2023-09-01' = {
  name: '${vmName}-nic'
  location: location
  properties: {
    ipConfigurations: [
      {
        name: 'ipconfig1'
        properties: {
          privateIPAllocationMethod: 'Dynamic'
          publicIPAddress: {
            id: publicIP.id
          }
          subnet: {
            id: vnet.properties.subnets[0].id
          }
        }
      }
    ]
    networkSecurityGroup: {
      id: nsg.id
    }
  }
}

// 仮想マシン (Spotインスタンス設定込み)
resource vm 'Microsoft.Compute/virtualMachines@2024-03-01' = {
  name: vmName
  location: location
  properties: {
    hardwareProfile: {
      vmSize: vmSize
    }
    osProfile: {
      computerName: vmName
      adminUsername: adminUsername
      linuxConfiguration: {
        disablePasswordAuthentication: true
        ssh: {
          publicKeys: [
            {
              path: '/home/${adminUsername}/.ssh/authorized_keys'
              keyData: sshPublicKey
            }
          ]
        }
      }
      // cloud-initによるセットアップ自動化
      // 記事の「3.2 GPUドライバ」と「4.1 Ollamaインストール」を自動実行
      customData: base64('''#cloud-config
package_update: true
packages:
  - ubuntu-drivers-common

runcmd:
  # GPUドライバのインストール
  - ubuntu-drivers autoinstall
  # Ollamaのインストール
  - curl -fsSL https://ollama.com/install.sh | sh
  - systemctl enable --now ollama
  # バックグラウンドでモデルをPull（時間がかかるため）
  - nohup ollama pull gpt-oss:20b &
  # ドライバ適用のため再起動（1分後）
  - shutdown -r +1
''')
    }
    storageProfile: {
      imageReference: imageReference
      osDisk: {
        createOption: 'FromImage'
        managedDisk: {
          storageAccountType: 'StandardSSD_LRS'
        }
        // モデルサイズに合わせてOSディスクを少し拡張しても良いが、デフォルト(30GB)でも要件(14-15GB)は満たす
      }
    }
    networkProfile: {
      networkInterfaces: [
        {
          id: nic.id
        }
      ]
    }
    priority: 'Spot' // Spotインスタンス設定
    evictionPolicy: 'Deallocate' // 容量不足時は「削除」ではなく「割り当て解除(停止)」
    billingProfile: {
      maxPrice: -1 // -1は「現在のオンデマンド価格を上限とする（実質制限なし）」設定
    }
  }
}

output sshCommand string = 'ssh ${adminUsername}@${publicIP.properties.ipAddress}'
