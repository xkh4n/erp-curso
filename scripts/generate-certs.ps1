#!/usr/bin/env pwsh
<#
.SYNOPSIS
    Genera certificados SSL autofirmados para Nginx proxy por ambiente
.DESCRIPTION
    Crea certificados y claves privadas para cada ambiente (dev/test/prod)
    usando OpenSSL. Los certificados son válidos por 365 días.
.PARAMETER Environment
    Ambiente para el cual generar certificados: dev, test, prod, o all
.EXAMPLE
    .\generate-certs.ps1 dev
    .\generate-certs.ps1 all
#>


param(
    [Parameter(Mandatory=$true)]
    [ValidateSet('dev', 'test', 'prod', 'all')]
    [string]$Environment
)

$ubicacion = ''
$ErrorActionPreference = 'Stop'

function Test-OpenSSL {
    try {
        $null = Get-Command openssl -ErrorAction Stop
        return $true
    } catch {
        return $false
    }
}

function Generate-Certificate {
    param(
        [string]$Env,
        [string]$CommonName,
        [int]$Days = 365
    )
    if($Env -eq 'dev') {
        $FolderEnv = 'Development'
    } elseif($Env -eq 'test') {
        $FolderEnv = 'Testing'
    } elseif($Env -eq 'prod') {
        $FolderEnv = 'Production'

    }
    $ubicacion = "secrets/$FolderEnv/security/certs"
    $certDir = "secrets/$FolderEnv/security/certs"
    $certFile = "$certDir/nginx.crt"
    $keyFile = "$certDir/nginx.key"

    Write-Host "Generando certificado para $FolderEnv..." -ForegroundColor Cyan

    # Crear directorio si no existe
    if (-not (Test-Path $certDir)) {
        New-Item -ItemType Directory -Path $certDir -Force | Out-Null
    }

    # Generar certificado autofirmado
    $opensslCmd = @(
        'req',
        '-x509',
        '-nodes',
        '-days', $Days,
        '-newkey', 'rsa:2048',
        '-keyout', $keyFile,
        '-out', $certFile,
        '-set_serial', '01',
        '-subj', "/C=CL/ST=Region/L=City/O=Corporate/OU=IT/CN=$CommonName"
    )

    try {
        & openssl $opensslCmd 2>&1 | Out-Null

        if ($LASTEXITCODE -eq 0) {
            Write-Host "  Certificado creado: $certFile" -ForegroundColor Green
            Write-Host "  Clave privada creada: $keyFile" -ForegroundColor Green

            # Mostrar información del certificado
            Write-Host "`n  📋 Información del certificado:" -ForegroundColor Yellow
            $certInfo = & openssl x509 -in $certFile -noout -subject -dates 2>&1
            $certInfo | ForEach-Object { Write-Host "     $_" -ForegroundColor Gray }
        } else {
            Write-Host "  Error generando certificado" -ForegroundColor Red
            return $false
        }
    } catch {
        Write-Host " Error: $_" -ForegroundColor Red
        return $false
    }

    return $true
}

# Main
Write-Host "`n╔════════════════════════════════════════════════════════════╗" -ForegroundColor Cyan
Write-Host "║     Generador de Certificados SSL - Nginx Proxy          ║" -ForegroundColor Cyan
Write-Host "╚════════════════════════════════════════════════════════════╝" -ForegroundColor Cyan

# Verificar OpenSSL
if (-not (Test-OpenSSL)) {
    Write-Host "OpenSSL no está instalado o no está en el PATH" -ForegroundColor Red
    Write-Host "Instalación:" -ForegroundColor Yellow
    Write-Host "  - Windows: winget install OpenSSL.Light" -ForegroundColor Gray
    Write-Host "  - O descarga desde: https://slproweb.com/products/Win32OpenSSL.html" -ForegroundColor Gray
    exit 1
}

$opensslVersion = & openssl version
Write-Host "OpenSSL encontrado: $opensslVersion" -ForegroundColor Green

# Generar certificados según ambiente
$environments = if ($Environment -eq 'all') { @('dev', 'test', 'prod') } else { @($Environment) }
$success = $true

foreach ($env in $environments) {
    $commonName = switch ($env) {
        'dev'  { 'localhost-dev' }
        'test' { 'localhost-test' }
        'prod' { 'sql-server-prod.corporate.local' }
    }

    $days = if ($env -eq 'prod') { 365 } else { 365 }

    if (-not (Generate-Certificate -Env $env -CommonName $commonName -Days $days)) {
        $success = $false
    }
}

# Resumen
Write-Host "`n════════════════════════════════════════════════════════════" -ForegroundColor Cyan
if ($success) {
    Write-Host "Certificados generados exitosamente" -ForegroundColor Green
    Write-Host "IMPORTANTE:" -ForegroundColor Yellow
    Write-Host "  - Los certificados son AUTOFIRMADOS (solo para dev/test)" -ForegroundColor Gray
    Write-Host "  - Para producción, usa certificados de una CA confiable" -ForegroundColor Gray
    Write-Host "  - Los clientes deberán confiar en estos certificados o usar -C (sqlcmd)" -ForegroundColor Gray
} else {
    Write-Host "Hubo errores generando algunos certificados" -ForegroundColor Red
    exit 1
}
