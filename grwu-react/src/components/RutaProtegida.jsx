import { Navigate, Outlet, useLocation } from 'react-router-dom';
import { useSesion } from '../context/SesionContext';

export default function RutaProtegida() {
  const { haySesion, cargandoSesion } = useSesion();
  const location = useLocation();

  if (cargandoSesion) {
    return <div className="container py-5 text-center">Cargando sesión...</div>;
  }

  if (!haySesion) {
    return <Navigate to="/login" replace state={{ from: location }} />;
  }

  return <Outlet />;
}