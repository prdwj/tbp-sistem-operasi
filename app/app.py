import os
import pymysql
from flask import Flask, jsonify

app = Flask(__name__)
app.config["DEBUG"] = False

def get_db_connection():
    return pymysql.connect(
        host=os.environ.get("DB_HOST", "127.0.0.1"),
        port=int(os.environ.get("DB_PORT", 3306)),
        user=os.environ.get("DB_USER", "webapp_user"),
        password=os.environ.get("DB_PASS", ""),
        database=os.environ.get("DB_NAME", "webapp_db"),
        connect_timeout=2,
        cursorclass=pymysql.cursors.DictCursor,
    )

@app.route("/")
def index():
    try:
        conn = get_db_connection()
        with conn.cursor() as cursor:
            cursor.execute("SELECT VERSION() AS db_version;")
            result = cursor.fetchone()
        conn.close()
        return jsonify({
            "status": "ok",
            "service": "Enterprise Multi-Tier WebApp",
            "database": "connected",
            "db_version": result["db_version"]
        }), 200
    except Exception:
        # Failure containment: kembalikan 503 ramah tanpa membocorkan stack trace
        return jsonify({
            "status": "service_unavailable",
            "message": "Layanan database sedang dalam pemulihan. Silakan coba beberapa saat lagi."
        }), 503

@app.route("/health")
def health():
    return jsonify({"status": "200 OK", "component": "backend-app"}), 200

if __name__ == "__main__":
    port = int(os.environ.get("APP_PORT", 8000))
    app.run(host="127.0.0.1", port=port)
