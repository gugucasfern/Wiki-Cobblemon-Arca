param([string]$PackDirectory = 'E:\Cobblemon\datapacks visuais')
$ErrorActionPreference = 'Stop'
$catalog = @{}
$seen = [System.Collections.Generic.HashSet[string]]::new()
$sources = @{}
# Nomes de exibição extraídos dos arquivos de idioma do Minecraft e dos mods.
$itemNames = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'cosmetic-item-names.json') -Raw -Encoding utf8 | ConvertFrom-Json -AsHashtable
$culture = [Globalization.CultureInfo]::GetCultureInfo('en-US')
foreach ($file in Get-ChildItem -LiteralPath $PackDirectory -File | Where-Object { $_.Extension -in '.zip','.jar' }) {
    $pack = switch -Wildcard ($file.Name) {
        '*caf*' { 'Cobblemon Cafe'; break }
        '*Cosmetic_Expansion*' { 'Cosmetic Expansion'; break }
        '*Halloween*' { 'Halloween Costumes'; break }
        '*MoreCosmetics*' { 'Cobblemon More Cosmetics'; break }
        '*StylesUponStyles*' { 'Styles Upon Styles'; break }
        '*Tuallly*' { "Tuallly's Cosmetics"; break }
        default { $file.BaseName }
    }
    $zip = [IO.Compression.ZipFile]::OpenRead($file.FullName)
    try {
        foreach ($entry in $zip.Entries | Where-Object { $_.FullName -match '^data/.+/cosmetic_items/.+\.json$' }) {
            $reader = [IO.StreamReader]::new($entry.Open())
            try { $rule = $reader.ReadToEnd() | ConvertFrom-Json } finally { $reader.Dispose() }
            foreach ($pokemon in $rule.pokemon) {
                foreach ($cosmetic in $rule.cosmeticItems) {
                    $item = [string]$cosmetic.consumedItem
                    $aspects = ($cosmetic.aspects -join ', ')
                    $key = "$pack|$pokemon|$item|$aspects"
                    if (!$seen.Add($key)) { continue }
                    if (!$catalog.ContainsKey($pokemon)) { $catalog[$pokemon] = [Collections.Generic.List[object]]::new() }
                    $catalog[$pokemon].Add([pscustomobject]@{Pack=$pack;Item=$item;Aspects=$aspects})
                    $sources[$pack] = 1
                }
            }
        }
    } finally { $zip.Dispose() }
}
if ($catalog.Count -eq 0) { throw 'Nenhuma regra de cosmético encontrada.' }
$lines = [Collections.Generic.List[string]]::new()
$lines.Add('# Roupas e cosméticos de Pokémon')
$lines.Add('')
$lines.Add('Confira os itens que aplicam cosméticos a cada Pokémon. Os nomes dos itens estão em inglês, como no jogo. Itens repetidos entre pacotes foram reunidos.')
$lines.Add('')
foreach ($pokemon in ($catalog.Keys | Sort-Object)) {
    $name = $culture.TextInfo.ToTitleCase($pokemon.Replace('_',' '))
    $name = $name.Replace('Ho Oh','Ho-Oh').Replace('Sirfetchd',"Sirfetch’d")
    $lines.Add('## '+$name)
    foreach ($option in ($catalog[$pokemon] | Sort-Object Item -Unique)) {
        $item = $option.Item
        $label = $itemNames[$item]
        if (!$label) { throw "Item sem nome de exibição no catálogo de idiomas: $item" }
        $lines.Add('- **'+$label+'**')
    }
    $lines.Add('')
}
$lines.Add('## Origem da lista')
$lines.Add('As associações foram extraídas das regras de itens cosméticos dos seguintes pacotes: '+(($sources.Keys | Sort-Object) -join ', ')+'. A presença dessas regras nos arquivos locais não confirma que todos os recursos estão habilitados no servidor.')
$target = Join-Path $PSScriptRoot 'guias\roupas-pokemon.md'
Set-Content -LiteralPath $target -Value $lines -Encoding utf8
Write-Output ('Catálogo gerado: '+$catalog.Count+' entradas de Pokémon, '+$seen.Count+' associações de item/visual.')
