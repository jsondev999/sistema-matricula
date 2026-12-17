import React from 'react';
import { useAuth } from './context/AuthContext';
import LoginPage from './pages/LoginPage';
import PortafolioPage from './pages/PortafolioPage';
import VoucherPagoPage from './pages/VoucherPagoPage';
import ColaVirtualPage from './pages/ColaVirtualPage';
import MatriculaPage from './pages/MatriculaPage';
import ConfirmacionPage from './pages/ConfirmacionPage';
import AdminReportesPage from './pages/AdminReportesPage';

function App() {
  const { user, view } = useAuth();

  // Si no hay usuario autenticado o la vista es login, mostrar LoginPage
  if (!user || view === 'login') {
    return <LoginPage />;
  }

  // Enrutamiento de vistas según rol y estado del estudiante
  switch (view) {
    case 'admin-reportes':
      return <AdminReportesPage />;
    case 'portafolio':
      return <PortafolioPage />;
    case 'voucher':
      return <VoucherPagoPage />;
    case 'cola':
      return <ColaVirtualPage />;
    case 'matricula':
      return <MatriculaPage />;
    case 'confirmacion':
      return <ConfirmacionPage />;
    default:
      return <LoginPage />;
  }
}

export default App;
