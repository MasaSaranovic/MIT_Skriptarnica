$ErrorActionPreference = 'Stop'
$projectId = 'mitskriptarnica26'
$endpoint = "http://127.0.0.1:8080/v1/projects/$projectId/databases/(default)/documents/products/STRIPE-LAB"
$product = @{
    fields = @{
        productId = @{ stringValue = 'STRIPE-LAB' }
        productTitle = @{ stringValue = 'Skriptarnica - testni proizvod' }
        productPrice = @{ stringValue = '1200.00' }
        productQuantity = @{ stringValue = '99' }
        productCategory = @{ stringValue = 'Books' }
        productDescription = @{ stringValue = 'Proizvod za Stripe test na vežbama.' }
        productImage = @{ stringValue = 'https://upload.wikimedia.org/wikipedia/commons/a/ab/Stack_of_Books.jpg' }
        createdAt = @{ timestampValue = [DateTime]::UtcNow.ToString('o') }
    }
}
Invoke-RestMethod -Method Patch -Uri $endpoint -ContentType 'application/json; charset=utf-8' `
    -Headers @{ Authorization = 'Bearer owner' } -Body ($product | ConvertTo-Json -Depth 5) | Out-Null
Write-Output 'Testni proizvod STRIPE-LAB dodat je u lokalni Firestore.'
