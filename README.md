PGS Natitingou - FIX

Si Vercel dit 'This page doesn't exist', c'est que index.html n'etait pas a la racine.

1. Sur GitHub, verifie que index.html est a la racine, PAS dans un dossier pgs-app/
2. Ajoute vercel.json a la racine
3. Sur Vercel > Deployments > ... > Redeploy
