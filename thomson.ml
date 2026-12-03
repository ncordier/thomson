(*
 # use "C:/Documents and Settings/Propriétaire/Mes documents/Illustrations TIPE/programme tipe/thomson.ml" ;;
*)
 
 #load "graphics.cma";;
 #use "C:/Program Files/Objective Caml/lib/list.ml";;
 #use "C:/Program Files/Objective Caml/lib/array.ml";;
 #use "C:/Program Files/Objective Caml/lib/random.ml";;
 #use "C:/Program Files/Objective Caml/lib/sys.ml";; 
 
let lancer nombre tentatives =

(* introduction des constantes et paramètres du programme *)
let pi = 3.1415926535897932385 ; in
let deux_pi = 6.2831853071795864770 ; in

(* coefficient de frottement apparaissant dans l'expression de la force de frottement *)
let cf = 0.1 ; in
(* intervalle de temps utilisé *)
let dt = 0.1 ; in
(* constante apparaissant dans l'expression de la force coulombienne *)
let k = 0.1 ; in
(* puissance apparaissant au dénominateur dans l'expression de la force coulombienne *)
let p = 2 ; in
(* puissance apparaissant au dénominateur dans l'expression de l'énergie potentielle *)
let s = 1 ; in
(* constante apparaissant dans le placement en spirale, d'après les essais rapportés dans un article *)
let hw = 3.6 ; in

let fabriquer_vecteur_nul () = make 3 0. ; in

let fabriquer_particule_nulle () =
	let particule = make 2 ( fabriquer_vecteur_nul () ) in
		particule.(0) <- ( fabriquer_vecteur_nul () ) ;
		particule.(1) <- ( fabriquer_vecteur_nul () ) ;
		particule ; in

let fabriquer_systeme_nul () =
	let systeme = make nombre ( fabriquer_particule_nulle () )
		in begin 
			for i = 0 to nombre - 1 do
				systeme.(i) <- ( fabriquer_particule_nulle () )
			done ;
		systeme ;
		end ; in
(* en écrivant cette fonction ainsi, il n'y a pas de problème de pointeurs avec caml *)

(* fonctions de calcul *)

let rec puissance x n =
	match n with
		|0 -> 1.
		|_ -> x *. (puissance x (n-1)) ; in

let reste_modulo_deux_pi x=
	let i = int_of_float(x /. deux_pi) in
	x -. (deux_pi *. float_of_int(i)) ; in
	
(* opérations sur les vecteurs *)

let somme_vecteurs vecteur ajout =
		for i = 0 to 2 do
			vecteur.(i) <- vecteur.(i) +. ajout.(i)
		done ; in
		
let produit_scalaire_canonique vect1 vect2 =
	let resultat = ref 0. in
		for i = 0 to 2 do
    		resultat := !resultat +. vect1.(i) *. vect2.(i)
  		done ;
  	!resultat ; in
	
let norme vecteur = sqrt (produit_scalaire_canonique vecteur vecteur) ; in

let multiplier_vecteur_facteur vecteur facteur =
		for i = 0 to 2 do
			vecteur.(i) <- (vecteur.(i) *. facteur)
		done ; in

let normaliser vecteur =
	let n = norme vecteur in
		if n = 0. 
			then () 
			else multiplier_vecteur_facteur vecteur (1. /. n) ; in
(* les vecteurs créés ne seront jamais nuls, ainsi ils correspondront bien à des points sur la sphère *)
	
(* opérations sur les points *)

let vecteur_ab a b =
	let x = b.(0)-.a.(0) and y = b.(1)-.a.(1) and z = b.(2)-.a.(2) in
			[|x;y;z|] ; in
		
let distance a b = norme (vecteur_ab a b) ; in
					
(* opérations sur les coordonnées des points *)

let vecteur_cartesien systeme i phi teta =
	  systeme.(i).(0).(0) <- sin(teta) *. cos(phi) ;
	  systeme.(i).(0).(1) <- sin(teta) *. sin(phi) ;
	  systeme.(i).(0).(2) <- cos(teta) ; in
		
(* opérations sur les particules *)
let position particule = particule.(0) ; in
let vitesse particule = particule.(1) ; in

(* placement aléatoire : normal-deviate method *)
let rec position_aleatoire part =
		let x = (Random.float 2.) -. 1. 
		and y = (Random.float 2.) -. 1. 
		and z = (Random.float 2.) -. 1. in
			if (x,y,z) <> (0.,0.,0.)
				then let u = [|x;y;z|] in
					begin
						normaliser u ;
						part.(0) <- u ;
					end ;
				else position_aleatoire part ; in
				
let initialisation_position systeme =
		for i = 0 to nombre - 1 do
			position_aleatoire systeme.(i) ;
		done ; in
				
(* placement aléatoire : trigonometry method *)
(* r désigne le rayon du cercle intersection de la sphère de rayon 1 centrée en 0 et du plan d'équation hauteur = z *)
let position_aleatoire_trigo part =
	let z = (Random.float 2.) -. 1.
	and t = deux_pi *. (Random.float 1.) in
		let r = sqrt( 1. -. z *. z) in
			let x = r *. cos(t)
			and y = r *. sin(t)
			in part.(0) <- [|x;y;z|] ; in

(* placement aléatoire utilisant les angles, c'est un bon contre-exemple *)
let initialisation_systeme_position_aleatoire_angles systeme =
	for i = 0 to nombre - 1 do
		let teta = pi *. (Random.float 1.) in
		let phi = 2. *. pi *. (Random.float 1.) in
		vecteur_cartesien systeme i phi teta ;
	done ; in
(* pas de problème de doublons en pratique. ATTENTION, c'est une mauvaise technique *)

(* placement en spirale *)
let placerspirale systeme =
	let kspirale = hw /. sqrt( float_of_int(nombre) ) and phi = ref 0. in
		for i = 0 to (nombre - 1) do (* pour les n particules *)
			let h = (if nombre > 1 then float_of_int(2*i) /. float_of_int(nombre - 1) else 2.) -. 1. in (* h décrit ainsi [-1,+1] *)
				let teta = acos h in
					begin
						if i = 0 or i = (nombre - 1) 
						then
							phi := 0.
						else
							phi := reste_modulo_deux_pi ( !phi +. kspirale /. sqrt(1. -. h *. h) ) ;
							vecteur_cartesien systeme i !phi teta ;
					end
		done ; in
			
let vecteur_de_part2_vers_part1 part2 part1 =
	let pos2 = (position part2) and pos1 = (position part1) in
		vecteur_ab pos2 pos1 ; in
		
let distance_de_part2_vers_part1 part2 part1 =
	norme ( vecteur_de_part2_vers_part1 part2 part1 ) ; in
	
let vecteur_unitaire_de_part2_vers_part1 part2 part1 =
	let u = vecteur_de_part2_vers_part1 part2 part1 in
		normaliser u ;
		u ; in	

let retour_sur_sphere particule =
	let n = norme (position particule) in
		for i = 0 to 2 do
			particule.(0).(i) <- (particule.(0).(i) /. n)
		done ; in

let retour_de_toutes_les_particules_sur_sphere systeme =
	for i = 0 to nombre - 1 do
		retour_sur_sphere systeme.(i)
	done ; in
	
(* opérations avancées *)

let annulation_vitesse part =
	for i = 0 to 2 do
		part.(1).(i) <- 0.
	done ; in
	
let annulation_de_toutes_les_vitesses systeme =
	for i = 0 to nombre - 1 do
		annulation_vitesse systeme.(i)
	done ; in
		
(* modèle physique *)

(* énergie potentielle *)
let energie_potentielle systeme =
	let q = ref 0. in
	for i = 0 to nombre - 2 do (* de la première particule à l'avant dernière *)
		for j = i + 1 to nombre - 1 do (* de la particule suivante à la dernière *)
			q:= !q +. (1. /. (puissance (distance_de_part2_vers_part1 systeme.(i) systeme.(j)) s) )
		done ;
	done ;
	!q ; in

(* force répulsive coulombienne *)
let force_exercée_par_part2_sur_part1 particule_1 particule_2 =
	let r = distance (position particule_1) (position particule_2) in
		if r = 0.
			then (fabriquer_vecteur_nul ())
			else let f1 = (k /. (puissance r p)) in
				let e_2vers1 = vecteur_unitaire_de_part2_vers_part1 particule_2 particule_1 in
				begin
					multiplier_vecteur_facteur e_2vers1 f1 ;
					e_2vers1 ;
				end ; in
				
(* bilan des forces utilisant le principe des actions réciproques, et un vecteur représentant toutes les forces *)

let vecteur_forces = make nombre (fabriquer_vecteur_nul ()) ; in

let restart_vecteur_forces () =
	for i = 0 to nombre - 1 do
		vecteur_forces.(i) <- (fabriquer_vecteur_nul ())
	done ; in

let compter_les_forces_coulombiennes systeme =
	for i = 0 to nombre - 2 do
		for j = i + 1 to nombre - 1 do
			let force = force_exercée_par_part2_sur_part1 systeme.(i) systeme.(j) in
				somme_vecteurs vecteur_forces.(i) force ;
				multiplier_vecteur_facteur force (-1.) ;
				somme_vecteurs vecteur_forces.(j) force ;
		done ;
	done ; in
	
(* force de frottement linéaire fluide *)
let ajout_des_forces_de_frottement systeme =
	for i = 0 to nombre - 1 do
		let vitesse = (make 3 0.) in
			somme_vecteurs vitesse systeme.(i).(1) ;
			multiplier_vecteur_facteur vitesse (-1. *. cf) ;
			somme_vecteurs vecteur_forces.(i) vitesse ;
	done ; in	
	
(* annulation de la composante normale de la résultante des forces *)
let supprimer_la_composante_normale_de_la_résultante_des_forces systeme =
	for i = 0 to nombre - 1 do
		let vecteur_unitaire_normal_vers_ext = vecteur_unitaire_de_part2_vers_part1 (fabriquer_particule_nulle ()) systeme.(i) in
		let valeur = produit_scalaire_canonique vecteur_forces.(i) vecteur_unitaire_normal_vers_ext in
			multiplier_vecteur_facteur vecteur_unitaire_normal_vers_ext (-1. *. valeur) ; (* dans le but de l'additionner ensuite *)
			somme_vecteurs vecteur_forces.(i) vecteur_unitaire_normal_vers_ext ;
	done ; in
(* utilisation du produit scalaire ; l'utilisation de rotations aurait entraîné
 de plus grandes erreurs numériques du fait de l'utilisation poussée des fonctions trigonométriques *)
	
(* mouvement du système *)
let action_sur_le_systeme systeme =
	compter_les_forces_coulombiennes systeme ;
	ajout_des_forces_de_frottement systeme ;
	supprimer_la_composante_normale_de_la_résultante_des_forces systeme ;
	for i = 0 to nombre - 1 do
		let v = systeme.(i).(1) in
		let deplacement = fabriquer_vecteur_nul () in
			somme_vecteurs deplacement v ;
			multiplier_vecteur_facteur deplacement dt ;
			somme_vecteurs systeme.(i).(0) deplacement ;
			multiplier_vecteur_facteur vecteur_forces.(i) dt ;
			somme_vecteurs v vecteur_forces.(i) ;
	done ;
	restart_vecteur_forces () ; in						
	
(* affichage des particules, utilisant des couleurs pour donner l'impression de profondeur *)

let affichage_cercle centre_p centre_q rayon_flottant =
	Graphics.set_color Graphics.black ;
	let a = (int_of_float centre_p) and b = (int_of_float centre_q) and r = (int_of_float rayon_flottant) in
	Graphics.draw_circle a b r ; in

let affichage_x_y_couleur syst rayon_flottant centre =
	let (p,q) = centre in
	for i = 0 to nombre - 1 do
		let x = int_of_float( syst.(i).(0).(0) *. rayon_flottant +. p ) in
		let y = int_of_float( syst.(i).(0).(1) *. rayon_flottant +. q ) in
		let c = int_of_float( syst.(i).(0).(2) *. 127.5 +. 127.5 ) in
			Graphics.set_color (Graphics.rgb 255 c 100) ;
			Graphics.fill_circle x y 2 ; (* plot x y ; *)
	done ; in
	
let affichage_y_z_couleur syst rayon_flottant centre =
	let (p,q) = centre in
	for i = 0 to nombre - 1 do
		let y = int_of_float( syst.(i).(0).(1) *. rayon_flottant +. p ) in
		let z = int_of_float( syst.(i).(0).(2) *. rayon_flottant +. q ) in
		let c = int_of_float( syst.(i).(0).(0) *. 127.5 +. 127.5 ) in
			Graphics.set_color (Graphics.rgb 255 c 100) ;
			Graphics.fill_circle y z 2 ; (* plot y z ; *)
	done ; in

let affichage_x_z_couleur syst rayon_flottant centre =
	let (p,q) = centre in
	for i = 0 to nombre - 1 do
		let x = int_of_float( syst.(i).(0).(0) *. rayon_flottant +. p ) in
		let z = int_of_float( syst.(i).(0).(2) *. rayon_flottant +. q ) in
		let c = int_of_float( syst.(i).(0).(1) *. 127.5 +. 127.5 ) in
			Graphics.set_color (Graphics.rgb 255 c 100) ;
			Graphics.fill_circle x z 2 ; (* plot x z ; *)
	done ; in
	
let affichage_resultat_couleur syst centre_flottant_p centre_flottant_q rayon_flottant =
	let r = 2. *. rayon_flottant in
	let centre_p2 = ( centre_flottant_p +. r +. 100.) in
	let centre_p3 = ( centre_p2 +. r +. 100.) in
		affichage_cercle centre_flottant_p centre_flottant_q rayon_flottant ;
		affichage_cercle centre_p2 centre_flottant_q rayon_flottant ;
		affichage_cercle centre_p3 centre_flottant_q rayon_flottant ;
	Graphics.set_color Graphics.red ;
		affichage_x_y_couleur syst rayon_flottant (centre_flottant_p , centre_flottant_q) ;
		affichage_y_z_couleur syst rayon_flottant (centre_p2 , centre_flottant_q) ;
		affichage_x_z_couleur syst rayon_flottant (centre_p3 , centre_flottant_q) ; in

(* fonctions d'affichage des coordonnées des particules permettant la sauvegarde de ceux-ci *)
let afficher_vecteur vecteur =
	print_string "[| " ;
	for i = 0 to length(vecteur) - 2 do
		print_float vecteur.(i) ;
		print_string " ; " ;
	done ;
	print_float vecteur.(length(vecteur) - 1) ;
	print_string " |]" ; in
	
let afficher_particule particule =
	print_string "[| " ;
	afficher_vecteur particule.(0) ;
	print_string " ; " ;
	afficher_vecteur particule.(1) ;
	print_string " |]" ; in
	
let afficher_systeme systeme =
	print_newline () ;
	print_string "[| " ;
	print_newline () ;
	for i = 0 to nombre - 2 do
		afficher_particule systeme.(i) ;
		print_string " ; " ;
		print_newline () ;
	done ;
	afficher_particule systeme.(nombre - 1) ;
	print_newline () ;	
	print_string " |]" ;
	print_newline () ; in
		
(* fonction d'affichage du contenu d'une liste contenant des distances *)
let afficher_liste liste =
	let temp = ref liste and k = ref 0 and n = ((nombre*(nombre - 1))/2) in
	print_string "[ " ;
	for i = 0 to n - 2 do
		begin
			if !k mod 6 = 0 
			then print_newline () ;
		end ;
		print_float (hd !temp) ;
		print_string " ; " ;
		temp := (tl !temp) ;
		k := !k + 1
	done ;
	print_float (hd !temp) ;
	print_string " |]" ; in
	
(* liste des (n-1)(n-2)/2 distances possibles entre les points, on trie cette liste (quicksort)
 et on trouve la distance minimale par la même occasion *)
let liste_des_distances systeme =
	let liste = ref [] in
	for i = 0 to nombre - 2 do
		for j = i + 1 to nombre - 1 do
			liste := [(distance_de_part2_vers_part1 systeme.(i) systeme.(j))]@(!liste)
		done ;
	done ;
	!liste ; in

let rec tri =
let rec boucle pivot gauche droite = function
	|[] -> (tri gauche)@[pivot]@(tri droite)
	|a::suite when (a < pivot) -> (boucle pivot (a::gauche) droite suite)
	|a::suite -> (boucle pivot gauche (a::droite) suite)
in function
	|[] -> []
	|a::suite -> (boucle a [] [] suite) ; in
	
(* création d'un système vide, à ne lancer que lors de la première exécution du programme *)
let systeme = fabriquer_systeme_nul () ; in

(* création d'un système de sauvegarde vide, à ne lancer que lors de la première exécution du programme *)
let sauvegarde = fabriquer_systeme_nul () ; in
let ep = ref 1000000. ; in

(* fonction de sauvegarde du systeme correspondant à ep la plus basse *)
(* on continue tout de même d'agir sur le systeme en cours *)
let verifier systeme ep_actuelle =
	if ( ep_actuelle < !ep )
		then
			for i = 0 to nombre - 1 do
				let p = fabriquer_vecteur_nul () and v = fabriquer_vecteur_nul () in
				somme_vecteurs p (systeme.(i).(0)) ;
				somme_vecteurs v (systeme.(i).(1)) ;
				sauvegarde.(i) <- [| p ; v |] ;
			done ;
			ep := ep_actuelle ; in
						  			  			  			  
(* 	lancement initialisant le systeme selon la méthode de la spirale,
	puis affichage de l'allure du systeme et de l'énergie potentielle *)
let debut_spirale () =
			placerspirale systeme ;
			Graphics.open_graph "" ;
			Graphics.clear_graph () ;
			affichage_resultat_couleur systeme 200. 200. 150. ; in
			  			  
(* 	lancement initialisant le systeme de façon aléatoire,
	puis affichage de l'allure du systeme et de l'énergie potentielle *)
let debut_aleatoire () =
			initialisation_position systeme ;
			Graphics.open_graph "" ;
			Graphics.clear_graph () ;
			affichage_resultat_couleur systeme 200. 200. 150. ; in
			
let rec evolution_sans_composante_normale systeme k =
	match k with
		|0 -> ()
		|_ -> begin
				action_sur_le_systeme systeme ;
				retour_de_toutes_les_particules_sur_sphere systeme ;
				(* verifier systeme (energie_potentielle systeme) ; *)
				evolution_sans_composante_normale systeme (k-1) ;
			  end ; in

(* 	le systeme continue à évoluer en fonction du nombre de tentatives,
	puis affichage de l'allure du systeme et de l'énergie potentielle *)
let continuer tentatives =
	evolution_sans_composante_normale systeme tentatives ;
	Graphics.open_graph "" ;
	Graphics.clear_graph () ;
	affichage_resultat_couleur systeme 200. 200. 150. ;
	let ep_actuelle = energie_potentielle systeme in
	(* *)verifier systeme ep_actuelle ;(* *) in
			
(* fonction permettant à l'utilisateur de "voir" bouger les points *)
let tester nb =
	let test = ref 0. in
	for i = 1 to nb do
		continuer 1 ;
	done ; in
	
debut_aleatoire () ;
let syst_init = systeme in
let ep_init = energie_potentielle syst_init ; in

let afficher_meilleur () =
	afficher_systeme sauvegarde ;
	Graphics.open_graph "" ;
	Graphics.clear_graph () ;
	affichage_resultat_couleur sauvegarde 200. 200. 150. ;
	print_newline () ;
	afficher_liste (tri (liste_des_distances sauvegarde)) ;
	print_newline () ;
	(ep_init , !ep) ; in

continuer tentatives ;

afficher_meilleur () ;;

(*
let a = time () ;;
lancer 10 10 ;;
time () -. a ;;
*)