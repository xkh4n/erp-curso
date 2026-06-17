param(
    [Parameter(Mandatory=$true)]
    [string]$env
)
if($env -ne 'dev' -and $env -ne 'prod' -and $env -ne 'test'){
    Write-Error "El parámetro enviado debe ser 'dev', 'prod' o 'test'"
    exit 1
}

# Definición de rutas
$composePath = switch($env){
    'dev'  { './bdd-compose.yml' }
#    'prod' { './Docker/Production/databases.compose.yml' }
#    'test' { './Docker/Testing/databases.compose.yml' }
}

$environmentPath = './secrets/.env'

$envStack = switch($env){
    'dev'  { './secrets/Development/.env' }
#    'prod' { './Docker/Production/.env' }
#    'test' { './Docker/Testing/.env' }
}

# --wait implica -d (detached) y espera a que los healthchecks pasen
docker compose -f $composePath --env-file $envStack --env-file $environmentPath up --wait --wait-timeout 300
#cls
#docker compose -f $composePath --env-file $envStack --env-file $environmentPath ps