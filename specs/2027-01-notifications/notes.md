# Notifications et extinction

## Rappel avant l'allumage programmé
- À chaque connexion au poêle, après un changement de programmation et après un changement
  de Chrono ou de mode automatique, l'app relit le programme suivi par le poêle et planifie
  une notification locale 1 h avant chacun des prochains allumages (jusqu'à 8, sur 15 jours).
- Un « allumage » est le premier créneau actif après un créneau éteint. Une plage qui passe
  minuit (dimanche 22 h → lundi 2 h) ne compte qu'un départ.
- Chrono coupé ou réglage désactivé : les rappels sont supprimés.
- Limite : le programme n'est lu que près du poêle. Un changement fait depuis le poêle ou une
  autre app n'est pris en compte qu'à la prochaine connexion. Rien ne permet de désactiver à
  distance : le Bluetooth ne porte pas.

## Alerte d'alarme
- Notification locale une seule fois par alarme, quand l'app lit un code ≠ 0 (le suivi est
  remis à zéro quand l'alarme disparaît).
- Limite : l'app libère le Bluetooth en quittant l'écran, donc l'alerte n'arrive que si l'app
  est ouverte près du poêle. Une vraie alerte en arrière-plan exigerait de garder la connexion
  (le poêle n'accepte qu'une connexion) ou une tâche de fond dont iOS décide l'horaire.

## Extinction trop longue : aucun raccourci documenté
- Notice Cherie 9 / 11 Evo : « l'allumage et l'extinction demandent quelques minutes, laisser
  faire sans intervenir ». Aucun réglage utilisateur de la durée ; les paramètres du cycle sont
  dans le menu technicien (« se reporter à la documentation de notre service technique »).
- Application officielle (The Mind) : aucune fonction d'extinction rapide. Le protocole définit
  deux bits de commande, `OFF_STRENGTH` (bit 3) et `SKIP_OP_PHASE` (bit 9), que l'application
  n'utilise jamais. Leur effet n'est pas documenté : ils ne sont pas utilisés ici, car une
  commande inconnue sur un appareil de chauffage est un risque, et couper le cycle peut
  laisser des granulés dans le creuset et des fumées.
- Pistes : demander au service technique Edilkamin le paramètre de durée de refroidissement du
  Cherie 11 Evo ; la fonction Easy Timer de l'app officielle n'accélère rien.
