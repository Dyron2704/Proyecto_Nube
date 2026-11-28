#!/bin/bash
set -e

dnf install -y nginx

cat > /usr/share/nginx/html/index.html <<EOF
<!doctype html>
<html lang="es">
<head>
  <meta charset="utf-8">
  <title>Librería Tinta</title>
</head>
<body>
  <h1>Librería Tinta</h1>
  <p><strong>Servidor 2</strong></p>
  <p>Tu librería de barrio. Historias para todos.</p>
  <h2>Visítanos</h2>
  <p>Calle de las Letras, 12, Madrid.</p>
  <p>Lunes a viernes de 10:00 a 20:00.
     Sábados de 10:00 a 14:00.</p>
  <h2>Nuestra recomendación</h2>
  <p>El principito, de Antoine de Saint-Exupéry:
     una historia para descubrir a cualquier edad.</p>
  <hr>
  <small>Desplegado por Dayron Lucero
  en el servidor $(hostname)
  el $(date '+%d/%m/%Y %H:%M')</small>
</body>
</html>
EOF

systemctl enable --now nginx