# Introducción

Este proyecto académico, desarrollado por un equipo de 3 personas, trata sobre la creación de un compilador para el lenguaje **menosC**, un lenguaje de programación basado en C pero simplificado. 

# Tecnologías y Herramientas

* **Lenguaje:** C.
* **Herramientas:** Flex (analizador léxico) y Bison (analizador sintáctico y semántico).

# Caracterísitcas

1. **Analizador léxico-sintáctico:** Reconocimiento de tokens y validación de la estructura gramatical
2. **Analizador semántico:** Detección de errores de tipos y comprobación de la coherencia lógica de las instrucciones
3. **Generación de código intermedio:** Traducción del código fuente a una representación intermedia funcional para su validación

# Otros

Usar el comando make para invocar el Makefile y generar el compilador (cmc)
Pasar al ejecutbale cmc, como argumento, los casos de prueba de /tmp