# Alarmes du poêle : cause et historique

Modèle visé : Edilkamin Cherie 11 Evo.

## Sources
- Registres et numérotation : lecture statique de l'application officielle « The Mind »
  (`com.edilkamin.stufe`). Aucun code de cette application n'est dans le dépôt.
- Textes : notice Cherie 9 Evo / 11 Evo, « Signalement d'éventuelles causes de blocage »
  (pages 68 à 70) et « 12 Alarmes » (page 57).

## Formats
| Donnée | Registre | Format |
|---|---|---|
| Alarme en cours | `0x02E6` | octet de poids fort, 0 = aucune |
| Nombre d'entrées | `0x033A` | octet de poids faible |
| Journal | `0x033C` | 100 entrées de 4 registres : heure Unix (mot faible puis mot fort), code dans l'octet faible du 3ᵉ, 4ᵉ inutilisé |

## Défaut corrigé
L'alarme n'était affichée que si `0x02E5` valait exactement 7. L'application officielle lit
cet état dans l'octet de poids fort : la condition n'était donc pas remplie. L'app affiche
maintenant l'alarme dès que son code est différent de 0.

## Choix faits sans confirmation
- Codes absents de la notice (13, 15 à 19, 21 à 24) : libellé repris de l'application
  officielle, sans cause ni conseil inventés.
- Codes où la notice et l'application diffèrent (5, 8, 20) : la notice l'emporte.
  Pour le 20, l'application dit « panne triac », la notice « panne motoréducteur ».
- Historique en lecture seule, relu à chaque ouverture, non conservé hors connexion.
- Journal lu par 8 entrées (l'application officielle en lit 25) pour que chaque réponse
  tienne dans un paquet Bluetooth.

## À confirmer sur le vrai poêle
- La lecture du journal est acceptée et les entrées sont cohérentes avec le menu « Alarmes ».
- Les dates : décalage possible d'une ou deux heures selon la façon dont le poêle horodate.
- Après 100 alarmes, quelles entrées le poêle conserve.
- L'acquittement (bit 1 de `0x031C`) : l'application officielle n'a pas été vue l'utiliser.
  Sur le poêle, un appui long sur On/Off déverrouille.
