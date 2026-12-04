# Correctif du Chrono (décembre 2026)

Formats revérifiés par lecture de l'application officielle The Mind 1.3.6
(interopérabilité ; aucun code repris). Remplace les hypothèses de `plan.md`.

| Sujet | Format vérifié | Ancienne hypothèse |
|---|---|---|
| Valeur d'un créneau | 0 éteint, 1 Économie, 2 Confort | Confort et Économie inversés |
| Grille | registre `k` = créneaux `8k…8k+7`, créneau `8k+j` aux bits `2j…2j+1`, octet haut d'abord | liste entière inversée |
| Programme | `0x04CE` en mode automatique, `0x04F8` en mode manuel (valeurs : puissance P1/P5) | toujours `0x04CE` |
| Ordre des jours | lundi = 0 | non confirmé |
| Chrono on/off `0x0522` | octet haut conservé, octet bas 1 ou 0 | bit 0 modifié |
| Mode auto `0x0523` | `0x0101` auto, `0x0001` manuel | auto écrit `0x0000` |
| Horloge `0x0316` | 4 registres : mois, jour, année, minute, heure, jour (dimanche = 0), seconde ; écriture sur 5 registres, le dernier `0x0100` | non gérée |

L'app règle désormais l'horloge à la connexion si elle dérive de plus de 90 s.

## À confirmer sur le vrai poêle (rien de tout ceci n'a été testé dessus)

1. L'écriture de l'horloge est acceptée (journal de diagnostic sans erreur).
2. Programmer un créneau commençant dans quelques minutes, Chrono activé : le
   poêle s'allume à l'heure prévue.
3. En mode manuel, les deux niveaux correspondent bien à des puissances basse et
   haute.
4. La grille écrite d'un bloc (128 octets chiffrés) passe en un seul envoi.

## Choix faits sans confirmation (à valider)

- Roue : le glissement peint de la demi-heure la plus proche du point de départ à
  celle du point d'arrivée ; un simple toucher peint la demi-heure visée.
- Envoi automatique des réglages après 1 s ; la programmation garde un envoi explicite
  et est relue après écriture.
- Aucune commande n'est gardée pour plus tard quand la connexion tombe.
- « Déconnecter » vaut jusqu'à ce que l'app soit quittée.
- L'état du poêle est relu toutes les 20 s tant que l'app est ouverte.
- Siri ouvre l'app (nécessaire pour le Bluetooth) ; l'allumage demande confirmation.
- La couche CoreBluetooth (reconnexion) n'est pas testable au simulateur.
