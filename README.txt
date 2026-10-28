TOMAHAWK v4.5 - Mantenimiento automatico de Windows
=====================================================

QUE HACE
  13 pasos automaticos, en este orden:
   1. TEMP        - borra temporales con mas de 7 dias (lo reciente se omite)
   2. CHKDSK      - escaneo de discos (solo lectura)
   3. DISM        - CheckHealth + RestoreHealth (reparacion de imagen)
   4. SFC         - reparacion de archivos del sistema
   5. WMI         - verificacion y reparacion del repositorio
   6. .NET        - diagnostico y habilitado de NetFx3
   7. WU Reset    - reset de componentes de Windows Update
   8. WU Errores  - eventos de Windows Update de los ultimos 7 dias
   9. SERVICIOS   - reinicio de servicios criticos
  10. DISM Store  - analisis del almacen de componentes
  11. DISM Clean  - limpieza profunda (ResetBase: no se puede deshacer)
  12. Volumenes   - escaneo y reparacion de NTFS
  13. TRIM        - optimizacion de SSD y desfragmentacion de HDD

COMO USAR
  1. Doble clic en TOMAHAWK.bat
  2. Aceptar el UAC (pide cuenta de Administrador)
  3. Esperar 7-11 minutos: barra de progreso, sin preguntas
  4. Al terminar queda abierta la ventana con el RESUMEN
  Los pasos largos son DISM (~3 min) y SFC (~2 min); el resto es rapido.

RESULTADOS
  OK       - paso sin problemas
  AVISO    - senal a revisar (se explica en la linea "  -> ...")
  FALLO    - el paso no pudo completarse
  OMITIDO  - paso desactivado en la configuracion
  En pantalla solo se ve el detalle de AVISO/FALLO; los OK van resumidos.

LOGS
  Carpeta: %LOCALAPPDATA%\Tomahawk\Logs
  Se conservan los ultimos 30 (rotacion automatica).
  Cada log trae la salida completa de los 13 pasos y la linea FIN.

REQUISITOS
  Windows 10 o superior, cuenta con rol Administrador.
  Portatil: basta copiar la carpeta entera (TOMAHAWK.bat,
  TOMAHAWK.ps1 y la subcarpeta Pasos\) a cualquier sitio, USB
  incluido. No instala nada. Cada uno de los 13 pasos vive en
  su fichero Pasos\01-..13-; si falta alguno, NO arranca y lo
  dice en rojo antes de tocar nada.

v4.5 - Diagnostico y Reparacion
