import { BrowserRouter, Route, Routes } from 'react-router-dom'
import { ProtectedRoute } from './components/ProtectedRoute'
import { AuthProvider } from './hooks/useAuth'
import Create from './pages/Create'
import Dashboard from './pages/Dashboard'
import Demo from './pages/Demo'
import Display from './pages/Display'
import Landing from './pages/Landing'
import Login from './pages/Login'
import NotFound from './pages/NotFound'
import Staff from './pages/Staff'
import Visitor from './pages/Visitor'

export default function App() {
  return (
    <AuthProvider>
      <BrowserRouter>
        <Routes>
          <Route path="/" element={<Landing />} />
          <Route path="/login" element={<Login />} />
          <Route
            path="/dashboard"
            element={
              <ProtectedRoute>
                <Dashboard />
              </ProtectedRoute>
            }
          />
          <Route path="/demo" element={<Demo />} />
          <Route path="/create" element={<Create />} />
          <Route path="/q/:slug" element={<Visitor />} />
          <Route path="/q/:slug/staff" element={<Staff />} />
          <Route path="/q/:slug/display" element={<Display />} />
          <Route path="*" element={<NotFound />} />
        </Routes>
      </BrowserRouter>
    </AuthProvider>
  )
}
