<p align="center">
  <img src="assets/logo.png" alt="Ember Relics Logo" width="128" />
</p>

# Ember Relics

**Ember Relics** é um jogo 3D *Top-Down Isométrico* de exploração e coleta sob pressão, com estética *Medieval Dark Fantasy*, desenvolvido na **Godot 4.7.2**.

Meu objetivo com o projeto era fazer o jogo mais básico possível usando extritamente assets gratuitos e programar usando IA (Google Gemini/Antigravity). É o primeiro de um desafio pessoal de 30 projetos, onde vou aumentar gradativamente a complexidade do escopo com projetos do início ao fim.

## Sobre o Jogo

Explore ruínas escuras guiado apenas pela luz da sua tocha, gerencie sua estamina e colete relíquias espalhadas pelo mapa antes que o tempo — e a chama — se apaguem.

### Mecânicas Principais
- **Câmera Isométrica Fixa:** Acompanha o jogador suavemente com controle de zoom pela roda do mouse.
- **Carga de Relíquias:** Carregue **1 relíquia por vez** até o Altar central. Carregar uma relíquia reduz sua velocidade e aumenta o custo de estamina ao correr.
- **Tocha & Cronômetro:** A intensidade e o alcance da luz da tocha diminuem conforme o tempo restante acaba. Entregar relíquias no Altar concede bônus de tempo.
- **Perigos:** Cair em buracos aplica uma penalidade de **5 segundos** de *respawn* no Altar e devolve a relíquia carregada ao seu ponto de origem.

## Controles

| Ação | Tecla / Entrada |
| :--- | :--- |
| Mover | `W` `A` `S` `D` / Setas |
| Correr (Sprint) | `Shift` |
| Zoom | Roda do Mouse |
| Reiniciar Run | `R` |

## Tecnologias
- **Engine:** Godot 4.7.2
- **Linguagem:** GDScript (tipagem estática estrita)

## Screenshots

![Main Menu](images/main-menu.png)

![Play](images/play.png)

![With Relic](images/with-relic.png)

![You Lose](images/you-lose.png)

![You Win](images/you-win.png)