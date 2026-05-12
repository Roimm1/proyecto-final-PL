FUENTE = netconfig
LIB = lfl

all: compile

compile:
	flex $(FUENTE).l
	bison -o $(FUENTE).tab.c $(FUENTE).y -yd
	gcc -o $(FUENTE) lex.yy.c $(FUENTE).tab.c netconfigFunciones.c -$(LIB) -ly

clean:
	rm -f $(FUENTE) lex.yy.c $(FUENTE).tab.c $(FUENTE).tab.h
	rm -rf configuracion

correctas:
	@for f in pruebas/correctas/*.txt; do \
		echo "=== $$f ===" && ./$(FUENTE) $$f; \
	done

incorrectas:
	@for f in pruebas/incorrectas/*.txt; do \
		echo "=== $$f ===" && ./$(FUENTE) $$f 2>&1 || true; \
	done