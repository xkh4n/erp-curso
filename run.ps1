param(
    [Parameter(Mandatory=$true, Position=0)]
    [string]$service,
    [Parameter(Position=1)]
    [string]$env
)

# Comando especial que no requiere ambiente
if ($service -eq 'fixendline') {
    & ./scripts/fix-line-endings.ps1
    exit 0
}

# Lista de comandos válidos que requieren ambiente
$validServices = @('bdd', 'mongokey', 'monitoring', 'certs', 'backend', 'frontend')

# Verificar si el servicio es válido
if ($service -notin $validServices) {
    Write-Host "❌ Servicio no reconocido: $service" -ForegroundColor Red
    Write-Host ""
    Write-Host "📋 Servicios disponibles:" -ForegroundColor Cyan
    Write-Host "  • fixendline          - Corregir terminaciones de línea (Windows)" -ForegroundColor Yellow
    Write-Host "  • bdd <ambiente>      - Levantar stack de bases de datos" -ForegroundColor Yellow
    Write-Host "  • mongokey <ambiente> - Generar keyfile de MongoDB" -ForegroundColor Yellow
    Write-Host "  • monitoring <ambiente> - Levantar stack de monitoreo" -ForegroundColor Yellow
    Write-Host "  • certs <ambiente>    - Generar certificados SSL" -ForegroundColor Yellow
    Write-Host "  • backend <ambiente>  - Levantar servicios backend" -ForegroundColor Yellow
    Write-Host "  • frontend <ambiente> - Levantar servicios frontend" -ForegroundColor Yellow
    Write-Host ""
    Write-Host "💡 Ambientes disponibles: dev, prod, test" -ForegroundColor Cyan
    exit 1
}

# Validar ambiente para comandos que lo requieren
if ([string]::IsNullOrEmpty($env)) {
    Write-Error "El parámetro de ambiente es requerido. Use 'dev', 'prod' o 'test'"
    exit 1
}

if ($env -ne 'dev' -and $env -ne 'prod' -and $env -ne 'test') {
    Write-Error "El parámetro enviado debe ser 'dev', 'prod' o 'test'"
    exit 1
}

# Crear monitoring-net (acceso público para CDN/assets)
$monitoringNet = "monitoring-$env"
if (-not (docker network ls --format '{{.Name}}' | Select-String -Pattern "^$monitoringNet$")) {
    Write-Host "  ✅ Creando $monitoringNet (internal: false)" -ForegroundColor Green
    docker network create --driver bridge $monitoringNet
}
switch ($service) {
    'bdd' {
        & ./scripts/databases.ps1 $env
    }
    'mongokey' {
        & ./scripts/generate-mongodb-keyfile.ps1 $env
    }
    'monitoring' {
        & ./scripts/monitoring.ps1 $env
    }
    'certs' {
        & ./scripts/generate-certs.ps1 $env
    }
    'backend' {
        # Crear backend-net (acceso público para CDN/assets)
        $backendNet = "backend-net-$env"
        if (-not (docker network ls --format '{{.Name}}' | Select-String -Pattern "^$backendNet$")) {
            Write-Host "  ✅ Creando $backendNet (internal: false)" -ForegroundColor Green
            docker network create --driver bridge $backendNet
        }
        & ./scripts/backend.ps1 $env
    }
    'frontend' {
        # Crear frontend-net si no existe
        $frontendNet = "frontend-net-$env"
        if (-not (docker network ls --format '{{.Name}}' | Select-String -Pattern "^$frontendNet$")) {
            Write-Host "  ✅ Creando $frontendNet (internal: false)" -ForegroundColor Green
            docker network create --driver bridge $frontendNet
        }
        & ./scripts/frontend.ps1 $env
    }
    default {
        # Este caso no debería ocurrir debido a la validación anterior
        Write-Error "Error inesperado en el switch"
        exit 1
    }
}